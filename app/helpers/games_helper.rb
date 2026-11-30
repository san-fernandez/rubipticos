# frozen_string_literal: true

# Lógica de presentación de la partida (las vistas solo imprimen).
module GamesHelper
  # Mismo formato que el cronómetro: 247 => "4:07"; desde la hora, 3847 => "1:04:07".
  def format_seconds(seconds)
    hours, rest = seconds.divmod(3600)
    minutes, secs = rest.divmod(60)
    return format("%d:%02d", minutes, secs) if hours.zero?

    format("%d:%02d:%02d", hours, minutes, secs)
  end
end
