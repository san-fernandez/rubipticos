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
  # Pistas escalonadas, siempre en este orden (regla del enunciado).
  HINTS = %i[type definitions indicators_and_material help].freeze
  MAX_HINTS = HINTS.size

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

  # Pistas ya pagadas, en orden. Con 2 pistas: [:type, :definitions].
  def unlocked_hints = HINTS.first(hints_used)

  # La próxima pista que se puede pedir, o nil si ya se usaron todas.
  def next_hint = HINTS[hints_used]

  # El jugador tocó "Jugar": arranca el reloj con la hora del servidor.
  # Si ya estaba en juego no hace nada, así tocar dos veces no reinicia el tiempo.
  def start!
    return if playing?
    raise NotPlayable, "La partida ya terminó." unless pending?

    update!(status: "playing", started_at: Time.current)
  end

  # Un intento de respuesta, validado en el servidor. Se compara normalizado
  # (TextNormalizer: sin tildes, mayúsculas, espacios ni signos; Ñ distinta de N).
  # Devuelve qué pasó, para que el controlador elija el aviso:
  #   :empty           vacío al normalizar: no consume intento
  #   :solved          acertó (el intento correcto también cuenta)
  #   :wrong           falló y le quedan intentos
  #   :out_of_attempts falló el último: termina rendida, con 0 puntos
  def guess!(text)
    ensure_playing!
    guess = TextNormalizer.call(text)
    return :empty if guess.empty?

    # Se suma acá y se guarda junto con el resto en una sola escritura.
    self.attempts_count += 1

    if guess == cryptic.normalized_answer
      solve!
      :solved
    elsif attempts_left.zero?
      finish!("surrendered")
      :out_of_attempts
    else
      save!
      :wrong
    end
  end

  # Pedir la siguiente pista. Resta puntos al resolver (lo calcula ScoreCalculator).
  def hint!
    ensure_playing!
    raise NotPlayable, "Ya usaste las #{MAX_HINTS} pistas." if hints_left.zero?

    update!(hints_used: hints_used + 1)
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

  # Racha, puntos y estado se guardan juntos: si falla el puntaje, no queda una racha sumada sin partida resuelta.
  def solve!
    transaction do
      now = Time.current
      days = StreakUpdater.call(player:, date: now.to_date)
      self.status = "solved"
      self.finished_at = now
      self.elapsed_seconds = (now - started_at).round
      self.points = ScoreCalculator.call(game: self, streak_days: days)
      save!
    end
  end

  # Cierra la partida sin puntos (rendirse o agotar los intentos).
  # El tiempo es del servidor: fin menos inicio, en segundos.
  def finish!(final_status)
    now = Time.current
    update!(status: final_status, finished_at: now, elapsed_seconds: (now - started_at).round, points: 0)
  end
end
