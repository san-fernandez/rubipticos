# frozen_string_literal: true

# Lógica de presentación de Mi racha (las vistas solo imprimen).
module StreaksHelper
  def days_text(days)
    days == 1 ? "1 día" : "#{days} días"
  end

  def game_result_label(game)
    game.solved? ? "Resuelto" : "Rendido"
  end

  # Cuántos días le faltan para la próxima insignia, o nil si ya tiene la más alta.
  def next_badge_text(player)
    next_badge = player.next_badge
    return nil if next_badge.nil?

    days, badge = next_badge
    "Te faltan #{days_text(days - player.best_streak)} de mejor racha para «#{badge}»."
  end
end
