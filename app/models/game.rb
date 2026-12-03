# frozen_string_literal: true

# El tiempo se toma en el servidor: el navegador nunca manda tiempos.
class Game < ApplicationRecord
  MAX_ATTEMPTS = 5
  # Se piden siempre en este orden.
  HINTS = %i[type definitions indicators_and_material help].freeze
  MAX_HINTS = HINTS.size

  class NotPlayable < StandardError; end

  belongs_to :player
  belongs_to :cryptic

  # validate: true: un estado desconocido da error de validación, no ArgumentError.
  enum :status, { pending: "pending", playing: "playing", solved: "solved", surrendered: "surrendered" },
       validate: true

  # También hay un índice único en la base.
  validates :cryptic_id, uniqueness: { scope: :player_id }
  validates :attempts_count, numericality: { only_integer: true, in: 0..MAX_ATTEMPTS }
  validates :hints_used, numericality: { only_integer: true, in: 0..MAX_HINTS }
  validates :points, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :started_at, presence: true, unless: :pending?
  validates :finished_at, :elapsed_seconds, presence: true, if: :finished?

  scope :open, -> { where(status: %w[pending playing]) }
  scope :finished, -> { where(status: %w[solved surrendered]) }

  def finished? = solved? || surrendered?

  def attempts_left = MAX_ATTEMPTS - attempts_count

  def hints_left = MAX_HINTS - hints_used

  def unlocked_hints = HINTS.first(hints_used)

  def next_hint = HINTS[hints_used]

  # Tocar Jugar dos veces no reinicia el reloj.
  def start!
    return if playing?
    raise NotPlayable, "La partida ya terminó." unless pending?

    update!(status: "playing", started_at: Time.current)
  end

  # Devuelve :empty (no consume intento), :solved, :wrong u :out_of_attempts.
  def guess!(text)
    ensure_playing!
    guess = TextNormalizer.call(text)
    return :empty if guess.empty?

    # Se guarda junto con el resultado, en una sola escritura.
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

  def hint!
    ensure_playing!
    raise NotPlayable, "Ya usaste las #{MAX_HINTS} pistas." if hints_left.zero?

    update!(hints_used: hints_used + 1)
  end

  def surrender!
    ensure_playing!
    finish!("surrendered")
  end

  private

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

  def finish!(final_status)
    now = Time.current
    update!(status: final_status, finished_at: now, elapsed_seconds: (now - started_at).round, points: 0)
  end
end
