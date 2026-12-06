# frozen_string_literal: true

# Métodos de racha y puntos que se le agregan al jugador. Están en un concern
# (y no directamente en player.rb) para no pisar los cambios de otro integrante
# en ese archivo. Player (app/models/player.rb) lo incluye con `include PlayerScoring`.
module PlayerScoring
  extend ActiveSupport::Concern

  # Insignias por mejor racha, de mayor a menor: se muestra la más alta alcanzada.
  STREAK_BADGES = [
    [ 30, "Leyenda" ],
    [ 14, "Imparable" ],
    [ 7, "Constante" ],
    [ 3, "En racha" ]
  ].freeze

  # Racha actual real. current_streak solo se actualiza cuando el jugador
  # resuelve un críptico, así que si dejó de jugar queda "vieja": si el último
  # día resuelto es anterior a ayer, la racha ya se cortó y vale 0.
  def effective_streak
    return 0 if last_solved_on.nil?
    return 0 if last_solved_on < Date.current.yesterday

    current_streak
  end

  # Nombre de la insignia más alta según la mejor racha, o nil si no llegó a ninguna.
  def streak_badge
    STREAK_BADGES.each do |days, badge|
      return badge if best_streak >= days
    end

    nil
  end

  # La próxima insignia que puede ganar, como [días, nombre]; nil si ya tiene la más alta.
  # reverse recorre de menor a mayor: la primera que todavía no alcanzó es la próxima.
  def next_badge
    STREAK_BADGES.reverse.each do |days, badge|
      return [ days, badge ] if best_streak < days
    end

    nil
  end

  # Puntos para la tabla: suma de las partidas resueltas desde el último reinicio.
  # La suma la hace la base (SUM), no Ruby.
  def total_points
    Leaderboard.counted_games(games).sum(:points)
  end
end
