# frozen_string_literal: true

# Una partida de un jugador con un críptico. Es una máquina de estados simple:
#
#   pending --(Jugar)--> playing --(acierta)--> solved
#                                 \--(se rinde o 5 fallos)--> surrendered
#
# Las reglas del juego viven acá, no en el controlador. El tiempo oficial se
# toma siempre en el servidor con Time.current; el navegador no manda tiempos.
class Game < ApplicationRecord
  MAX_ATTEMPTS = 5
  MAX_HINTS = 4

  # Se lanza cuando se intenta una acción que el estado no permite
  # (por ejemplo, adivinar en una partida terminada).
  class NotPlayable < StandardError; end

  belongs_to :player
  belongs_to :cryptic

  # validate: true hace que un estado desconocido sea un error de validación
  # en lugar de una excepción ArgumentError.
  enum :status, { pending: "pending", playing: "playing", solved: "solved", surrendered: "surrendered" },
       validate: true

  # Un críptico se juega una sola vez por jugador. También está en la base:
  # índice único [player_id, cryptic_id].
  validates :cryptic_id, uniqueness: { scope: :player_id }
  validates :attempts_count, numericality: { only_integer: true, in: 0..MAX_ATTEMPTS }
  validates :hints_used, numericality: { only_integer: true, in: 0..MAX_HINTS }
  validates :points, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  scope :open, -> { where(status: %w[pending playing]) }
  scope :finished, -> { where(status: %w[solved surrendered]) }

  def finished? = solved? || surrendered?

  def attempts_left = MAX_ATTEMPTS - attempts_count

  def hints_left = MAX_HINTS - hints_used
end
