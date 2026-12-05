# frozen_string_literal: true

class Game < ApplicationRecord
  MAX_ATTEMPTS = 5
  HINTS = %i[type definitions indicators_and_material help].freeze
  MAX_HINTS = HINTS.size

  class NotPlayable < StandardError; end

  belongs_to :player
  belongs_to :cryptic

  enum :status, { pending: "pending", playing: "playing", solved: "solved", surrendered: "surrendered" },
       validate: true

  validates :cryptic_id, uniqueness: { scope: :player_id }
  validates :attempts_count, numericality: { only_integer: true, in: 0..MAX_ATTEMPTS }
  validates :hints_used, numericality: { only_integer: true, in: 0..MAX_HINTS }
  validates :points, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :started_at, presence: true, unless: :pending?
  validates :finished_at, :elapsed_seconds, presence: true, if: :finished?
  validate :single_open_game, if: -> { open? && (new_record? || status_changed?) }

  scope :open, -> { where(status: %w[pending playing]) }
  scope :finished, -> { where(status: %w[solved surrendered]) }

  def finished? = solved? || surrendered?

  def open? = pending? || playing?

  def attempts_left = MAX_ATTEMPTS - attempts_count

  def hints_left = MAX_HINTS - hints_used

  def unlocked_hints = HINTS.first(hints_used)

  def next_hint = HINTS[hints_used]

  # Cada acción bloquea la fila (with_lock la vuelve a leer de la base): dos
  # pedidos simultáneos, como un doble click, no pueden perder intentos ni
  # pistas, ni rendir una partida que el otro pedido acaba de resolver.
  def start!
    with_lock do
      next if playing?
      raise NotPlayable, "La partida ya terminó." unless pending?

      update!(status: "playing", started_at: Time.current)
    end
  end

  def guess!(text)
    guess = TextNormalizer.call(text)

    with_lock do
      ensure_playing!
      next :empty if guess.empty?

      self.attempts_count += 1
      evaluate!(guess)
    end
  end

  def hint!
    with_lock do
      ensure_playing!
      raise NotPlayable, "Ya usaste las #{MAX_HINTS} pistas." if hints_left.zero?

      update!(hints_used: hints_used + 1)
    end
  end

  def surrender!
    with_lock do
      ensure_playing!
      finish!("surrendered")
    end
  end

  private

  def ensure_playing!
    raise NotPlayable, "La partida no está en juego." unless playing?
  end

  def evaluate!(guess)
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

  # Una sola partida abierta por jugador (también lo garantiza un índice en la base).
  def single_open_game
    return unless Game.open.where(player_id:).where.not(id:).exists?

    errors.add(:base, "ya tenés una partida sin terminar")
  end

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
