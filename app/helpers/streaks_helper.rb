# frozen_string_literal: true

# Lógica de presentación de Mi racha (las vistas solo imprimen).
module StreaksHelper
  def days_text(days)
    DisplayFormat.days(days)
  end

  # Si no la resolvió, usa el mismo texto que la pantalla de la partida
  # (GamesHelper#surrendered_title): "Te rendiste" o "Se terminaron los intentos".
  def game_result_label(game)
    return "Resuelto" if game.solved?

    surrendered_title(game)
  end

  # Cuántos días le faltan para la próxima insignia, o nil si ya tiene la más alta.
  def next_badge_text(player)
    next_badge = player.next_badge
    return nil if next_badge.nil?

    days, badge = next_badge
    missing = days - player.best_streak
    verb = missing == 1 ? "Te falta" : "Te faltan"
    "#{verb} #{days_text(missing)} de mejor racha para «#{badge}»."
  end
end
