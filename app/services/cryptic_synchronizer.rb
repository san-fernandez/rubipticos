# frozen_string_literal: true

require "net/http"

# Trae el catálogo de crípticos por HTTP y lo guarda en la base.
#
#   CrypticSynchronizer.call(user: Current.user, url: Setting.current.source_url) # => SyncLog
#
# Reglas:
# - GET con un timeout total de 10 s (sin reintentos). Sigue hasta 2 redirecciones
#   http/https. Si falla la red o el JSON no sirve, no se toca nada.
# - Si la versión y la URL son las mismas que en la última sincronización exitosa:
#   "Sin cambios". Si cambia cualquiera de las dos, se vuelve a sincronizar.
# - Cada críptico se identifica por su id de la fuente: se crea o se actualiza.
#   Su origen es el host de la URL de la última sincronización que lo trajo.
# - Un críptico inválido (o con id repetido) se saltea y se informa con su motivo.
# - Los que ya no vienen en la fuente se desactivan, nunca se borran. Si vuelven
#   a aparecer, se reactivan. Los que el admin desactivó a mano siguen inactivos.
# - Un catálogo sin crípticos se rechaza: vaciaría el juego entero.
# - Cada corrida queda registrada en un SyncLog, también si falla por un error
#   inesperado (por ejemplo, al guardar en la base): el admin ve el informe de
#   falla en vez de un error 500, y el detalle técnico queda en el log del servidor.
class CrypticSynchronizer
  class FetchError < StandardError; end

  UNEXPECTED_ERROR_MESSAGE = "Ocurrió un error inesperado y no se guardó ningún cambio. " \
                             "El detalle quedó en el log del servidor."

  TIMEOUT = 10
  MAX_REDIRECTS = 2

  # Campo del JSON => columna de la tabla cryptics.
  FIELD_MAP = {
    "enunciado" => :statement, "enumeracion" => :enumeration, "respuesta" => :answer,
    "definiciones" => :definitions, "indicadores" => :indicators, "material" => :material,
    "tipo" => :cryptic_type, "dificultad" => :difficulty, "ayuda" => :help,
    "explicacion" => :explanation, "autor" => :author
  }.freeze

  # Columnas que no son contenido del críptico: si solo cambian estas, no cuenta como actualizado.
  BOOKKEEPING_COLUMNS = %w[origin active missing_from_source].freeze

  NETWORK_ERRORS = [
    SocketError, SystemCallError, IOError, OpenSSL::SSL::SSLError, Net::HTTPBadResponse, Net::ProtocolError
  ].freeze

  def self.call(...) = new(...).call

  def initialize(user:, url:)
    @user = user
    @url = url
    @counts = Hash.new(0)
    @rejections = []
    @seen_ids = []
  end

  def call
    catalog = fetch_catalog
    version = catalog.fetch("version").to_s
    return log!(status: "unchanged", version:) if already_synced?(version)

    ActiveRecord::Base.transaction do
      catalog.fetch("cripticos").each { |item| import(item) }
      deactivate_missing!
      Setting.current.update!(last_synced_version: version, last_synced_url: @url)
    end
    log!(status: "ok", version:)
  rescue FetchError => e
    Rails.logger.error("[CrypticSynchronizer] #{@url}: #{e.message}")
    log!(status: "failed", error_message: e.message)
  rescue StandardError => e
    Rails.logger.error("[CrypticSynchronizer] #{@url}: #{e.class}: #{e.message}\n#{e.backtrace&.first(10)&.join("\n")}")
    discard_report!
    log!(status: "failed", error_message: UNEXPECTED_ERROR_MESSAGE)
  end

  private

  def already_synced?(version)
    setting = Setting.current
    version == setting.last_synced_version && @url == setting.last_synced_url
  end

  def fetch_catalog
    response = Timeout.timeout(TIMEOUT) { http_get(source_uri) }
    raise FetchError, "La fuente respondió con el código HTTP #{response.code}." unless response.is_a?(Net::HTTPSuccess)

    validate_catalog!(JSON.parse(response.body))
  rescue JSON::ParserError
    raise FetchError, "La respuesta de la fuente no es un JSON válido."
  rescue Timeout::Error
    raise FetchError, "La fuente no respondió en #{TIMEOUT} segundos."
  rescue *NETWORK_ERRORS => e
    Rails.logger.error("[CrypticSynchronizer] #{e.class}: #{e.message}")
    raise FetchError, network_error_message(e)
  end

  def validate_catalog!(catalog)
    raise FetchError, "El catálogo no tiene el formato esperado." unless catalog.is_a?(Hash)
    raise FetchError, "El catálogo no indica su versión." unless valid_version?(catalog["version"])
    raise FetchError, "El catálogo no tiene la lista de crípticos." unless catalog["cripticos"].is_a?(Array)
    raise FetchError, "El catálogo no trae ningún críptico." if catalog["cripticos"].empty?

    catalog
  end

  def valid_version?(version) = (version.is_a?(String) || version.is_a?(Numeric)) && version.to_s.present?

  def network_error_message(error)
    case error
    when SocketError then "No se encontró el servidor de la fuente."
    when Errno::ECONNREFUSED then "El servidor de la fuente rechazó la conexión."
    when OpenSSL::SSL::SSLError then "No se pudo establecer una conexión segura con la fuente."
    else "No se pudo conectar con la fuente."
    end
  end

  def source_uri = @source_uri ||= parse_uri(@url)

  def parse_uri(url)
    uri = URI.parse(url.to_s)
    raise FetchError, "La URL de la fuente no es válida: #{url}" unless uri.is_a?(URI::HTTP) && uri.host.present?

    uri
  rescue URI::InvalidURIError
    raise FetchError, "La URL de la fuente no es válida: #{url}"
  end

  # Net::HTTP reintenta una vez los GET por defecto: con max_retries = 0 el
  # timeout no se duplica. Sigue redirecciones (GitHub Pages redirige http a https).
  def http_get(uri, redirects_left = MAX_REDIRECTS)
    response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https",
                                                   open_timeout: TIMEOUT, read_timeout: TIMEOUT,
                                                   write_timeout: TIMEOUT, max_retries: 0) do |http|
      http.get(uri.request_uri)
    end
    return response unless response.is_a?(Net::HTTPRedirection)
    raise FetchError, "La fuente redirige demasiadas veces." if redirects_left.zero?

    http_get(parse_uri(uri.merge(response["location"].to_s)), redirects_left - 1)
  end

  # Crea o actualiza un críptico. Si viene inválido, se saltea y se anota el
  # motivo: si ya existía, se queda con su versión anterior.
  def import(item)
    source_id = item["id"].to_s if item.is_a?(Hash)
    return reject!(nil, "no tiene id") if source_id.blank?
    return reject!(source_id, "el id está repetido en la fuente") if @seen_ids.include?(source_id)

    @seen_ids << source_id
    cryptic = Cryptic.find_or_initialize_by(source_id:)
    cryptic.assign_attributes(FIELD_MAP.to_h { |field, column| [ column, item[field] ] }.merge(origin:))
    cryptic.assign_attributes(active: true, missing_from_source: false) if cryptic.new_record? || cryptic.missing_from_source?
    persist(cryptic)
  end

  def persist(cryptic)
    new_record = cryptic.new_record?
    content_changed = (cryptic.changed - BOOKKEEPING_COLUMNS).any?
    return reject!(cryptic.source_id, cryptic.errors.full_messages.to_sentence) unless cryptic.save

    @counts[:created] += 1 if new_record
    @counts[:updated] += 1 if !new_record && content_changed
  end

  # Los activos que no vinieron se desactivan y se marcan como faltantes, para
  # poder reactivarlos si vuelven. Los que el admin ya había desactivado a mano
  # no se marcan: si vuelven a la fuente, siguen inactivos.
  def deactivate_missing!
    missing = Cryptic.active.where.not(source_id: @seen_ids)
    @counts[:deactivated] = missing.update_all(active: false, missing_from_source: true)
  end

  # Si la transacción se deshizo, lo que se contó en memoria ya no es cierto:
  # el informe de la falla no tiene que mostrar creados ni rechazados.
  def discard_report!
    @counts.clear
    @rejections.clear
  end

  def reject!(id, reason)
    @rejections << { "id" => id, "motivo" => reason }
  end

  # De dónde vino el críptico: la API de la cátedra, un fork o un servidor local.
  def origin
    @origin ||= source_uri.port.in?([ 80, 443 ]) ? source_uri.host : "#{source_uri.host}:#{source_uri.port}"
  end

  def log!(**attrs)
    SyncLog.create!(user: @user, created_count: @counts[:created], updated_count: @counts[:updated],
                    deactivated_count: @counts[:deactivated], rejected_count: @rejections.size,
                    rejections: @rejections, **attrs)
  end
end
