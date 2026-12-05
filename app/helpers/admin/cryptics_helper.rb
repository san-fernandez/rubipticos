# frozen_string_literal: true

# Presentación del catálogo en el admin. En las estadísticas, sin datos
# (nadie lo jugó o nadie lo resolvió) se muestra una raya.
module Admin::CrypticsHelper
  NO_DATA = "—"

  def stat_percent(value) = value.nil? ? NO_DATA : "#{value} %"

  def stat_duration(seconds) = seconds.nil? ? NO_DATA : DisplayFormat.duration(seconds)

  # Aviso después de activar, desactivar o reservar un críptico.
  def cryptic_update_notice(cryptic)
    if cryptic.saved_change_to_daily_candidate?
      state = cryptic.daily_candidate? ? "quedó reservado" : "ya no está reservado"
      return "El críptico #{cryptic.source_id} #{state} para el Críptico del día."
    end

    "El críptico #{cryptic.source_id} quedó #{cryptic.active? ? 'activo' : 'inactivo'}."
  end
end
