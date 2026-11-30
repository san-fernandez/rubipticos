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
  # Una partida que ya arrancó siempre tiene hora de inicio (también en la base:
  # games_started_at_check). Sin ella no se puede calcular el tiempo.
  validates :started_at, presence: true, unless: :pending?
  # Una partida terminada siempre tiene su tiempo (también en la base:
  # games_finished_at_check y games_elapsed_seconds_check).
  validates :finished_at, :elapsed_seconds, presence: true, if: :finished?

  scope :open, -> { where(status: %w[pending playing]) }
  scope :finished, -> { where(status: %w[solved surrendered]) }

  def finished? = solved? || surrendered?

  def attempts_left = MAX_ATTEMPTS - attempts_count

  def hints_left = MAX_HINTS - hints_used

  # El jugador tocó "Jugar": arranca el reloj con la hora del servidor.
  # Si ya estaba en juego no hace nada, así tocar dos veces no reinicia el tiempo.
  def start!
    return if playing?
    raise NotPlayable, "La partida ya terminó." unless pending?

    update!(status: "playing", started_at: Time.current)
  end

  # Botón Rendirse: revela la respuesta y suma 0 puntos.
  def surrender!
    ensure_playing!
    finish!("surrendered")
  end

  private

  # Responder, pedir pista y rendirse solo se pueden con la partida en juego.
  def ensure_playing!
    raise NotPlayable, "La partida no está en juego." unless playing?
  end

  # Cierra la partida sin puntos (rendirse o agotar los intentos).
  # El tiempo es del servidor: fin menos inicio, en segundos.
  def finish!(final_status)
    now = Time.current
    update!(status: final_status, finished_at: now, elapsed_seconds: (now - started_at).round, points: 0)
  end
end
