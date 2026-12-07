# frozen_string_literal: true

# Formatos de texto que comparten las vistas (por los helpers) y los servicios
# (ShareText), para que el mismo dato se lea igual en todo el sitio.
module DisplayFormat
  module_function

  # Mismo formato que el cronómetro (cronometro_controller.js):
  # 247 → "4:07"; desde la hora, 3847 → "1:04:07".
  def duration(seconds)
    hours, rest = seconds.to_i.divmod(3600)
    minutes, secs = rest.divmod(60)
    return format("%d:%02d", minutes, secs) if hours.zero?

    format("%d:%02d:%02d", hours, minutes, secs)
  end

  # 1 → "1 día"; 4 → "4 días".
  def days(count) = count == 1 ? "1 día" : "#{count} días"
end
