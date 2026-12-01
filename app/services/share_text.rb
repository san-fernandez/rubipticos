# frozen_string_literal: true

# Arma el texto para compartir por WhatsApp una partida resuelta.
# El enunciado pide que NO revele la respuesta: solo dice qué críptico era
# (por dificultad, o si era el del día), tiempo, pistas, puntos y racha.
class ShareText
  def self.call(game:, url:)
    lines = [
      "Resolví #{cryptic_label(game)} en Rubípticos en #{format_time(game.elapsed_seconds)} #{hints_label(game.hints_used)}.",
      "#{game.points} puntos · Racha: #{days_label(game.player.effective_streak)}",
      "¿Te animás? #{url}"
    ]
    lines.join("\n")
  end

  def self.cryptic_label(game)
    if game.daily?
      "el Críptico del día"
    else
      "un críptico #{Cryptic::DIFFICULTY_LABELS[game.cryptic.difficulty].downcase}"
    end
  end

  # 240 segundos → "4:00".
  def self.format_time(seconds)
    minutes, rest = seconds.divmod(60)
    "#{minutes}:#{rest.to_s.rjust(2, "0")}"
  end

  def self.hints_label(hints_used)
    if hints_used.zero?
      "sin pistas"
    elsif hints_used == 1
      "con 1 pista"
    else
      "con #{hints_used} pistas"
    end
  end

  def self.days_label(days)
    days == 1 ? "1 día" : "#{days} días"
  end

  private_class_method :cryptic_label, :format_time, :hints_label, :days_label
end
