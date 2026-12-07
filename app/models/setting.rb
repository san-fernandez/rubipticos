# frozen_string_literal: true

# Configuración general del sitio. Hay una sola fila: siempre se usa Setting.current.
class Setting < ApplicationRecord
  DEFAULT_SOURCE_URL = "https://ecorrons.github.io/cryptics-api/v1/cryptics.json"
  DEFAULT_WELCOME_TEXT = "¡Bienvenido a Rubípticos! Elegí una dificultad y resolvé crípticos para sumar puntos."
  WELCOME_TEXT_MAX_LENGTH = 1000
  INVALID_URL_MESSAGE = "tiene que ser una URL http o https"

  # make_regexp no está anclada: sin \A y \z aceptaría cualquier texto que contenga una URL.
  URL_FORMAT = /\A#{URI::DEFAULT_PARSER.make_regexp(%w[http https])}\z/

  validates :source_url, presence: true, format: { with: URL_FORMAT, message: INVALID_URL_MESSAGE }
  validate :source_url_has_host
  validates :welcome_text, length: { maximum: WELCOME_TEXT_MAX_LENGTH }
  validate :single_row, on: :create

  def self.current
    first_or_create!(source_url: DEFAULT_SOURCE_URL, welcome_text: DEFAULT_WELCOME_TEXT)
  end

  # Reiniciar la tabla de posiciones NO borra partidas: guarda desde cuándo
  # se cuenta. El ranking (P3) solo suma partidas resueltas después de esta
  # fecha; el historial de cada jugador queda intacto.
  def reset_leaderboard!
    update!(leaderboard_reset_at: Time.current)
  end

  private

  # "http://" pasa la regexp pero no tiene servidor.
  def source_url_has_host
    return if errors.include?(:source_url) || URI.parse(source_url).host.present?

    errors.add(:source_url, INVALID_URL_MESSAGE)
  rescue URI::InvalidURIError
    errors.add(:source_url, INVALID_URL_MESSAGE)
  end

  def single_row
    errors.add(:base, "ya existe la configuración del sitio") if Setting.exists?
  end
end
