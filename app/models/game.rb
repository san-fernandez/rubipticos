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

  # Pistas que este críptico tiene para mostrar, en orden. Las que no tienen
  # contenido se saltean y no restan puntos (una doble definición no tiene
  # indicador ni material: pasa de la definición a la ayuda).
  def available_hints = HINTS.select { |hint| hint_available?(hint) }

  def hints_left = available_hints.size - hints_used

  def unlocked_hints = available_hints.first(hints_used)

  def next_hint = available_hints[hints_used]

  # with_lock: dos pedidos a la vez (doble click) no pisan la partida.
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
      raise NotPlayable, "Ya usaste todas las pistas." unless hints_left.positive?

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

  def hint_available?(hint)
    case hint
    when :definitions then cryptic.definitions.any?
    when :indicators_and_material then cryptic.indicators.any? || cryptic.material.any?
    when :help then cryptic.help.present?
    else true
    end
  end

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
