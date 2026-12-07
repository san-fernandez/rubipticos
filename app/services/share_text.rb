# frozen_string_literal: true

# Arma el texto para compartir por WhatsApp una partida resuelta.
# El enunciado pide que NO revele la respuesta: solo dice qué críptico era
# (por dificultad, o si era el del día), tiempo, pistas, puntos y racha.
class ShareText
  def self.call(game:, url:)
    lines = [
      "Resolví #{cryptic_label(game)} en Rubípticos en #{DisplayFormat.duration(game.elapsed_seconds)} #{hints_label(game.hints_used)}.",
      # Es la racha actual del jugador, no la del momento en que resolvió. Como el
      # botón se muestra justo después de resolver, en ese momento coinciden.
      "#{game.points} puntos · Racha: #{DisplayFormat.days(game.player.effective_streak)}",
      "¿Te animás? #{url}"
    ]
    lines.join("\n")
  end

  def self.cryptic_label(game)
    if game.daily?
      "el Críptico del día"
    else
      "un críptico #{game.cryptic.difficulty_label.downcase}"
    end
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

  private_class_method :cryptic_label, :hints_label
end
