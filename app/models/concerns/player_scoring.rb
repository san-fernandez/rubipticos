# frozen_string_literal: true

# Métodos de racha que la Persona 3 le agrega al jugador. Están en un concern
# (y no directamente en player.rb, que es de la Persona 4) para que cada uno
# trabaje en su archivo. Player lo incluye con `include PlayerScoring`.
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
end
