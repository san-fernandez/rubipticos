# frozen_string_literal: true

# Actualiza la racha de un jugador cuando RESUELVE un críptico y devuelve los
# días de racha contando hoy (ScoreCalculator los usa para el factor de racha).
# Lo llama Game#solve! (app/models/game.rb), dentro de la misma transacción que guarda
# los puntos: si algo falla, la racha tampoco se guarda.
#
# Decisión del grupo: un día cuenta si el jugador resolvió al menos un críptico.
# Rendirse no pasa por acá, así que no suma.
class StreakUpdater
  def self.call(player:, date:)
    # Si llega una fecha anterior al último día resuelto, no se toca nada: la
    # racha no puede ir para atrás. Con Date.current no pasa, pero así queda cerrado.
    return player.current_streak if player.last_solved_on && date < player.last_solved_on

    current_streak = new_streak(player, date)
    best_streak = [ player.best_streak, current_streak ].max

    # update_columns guarda solo las columnas de la racha, sin volver a validar
    # el jugador. Si se usara save!, también se validaría el nombre: un jugador
    # cuyo nombre contiene un término que el admin bloqueó después ya no podría resolver más crípticos.
    player.update_columns(current_streak: current_streak, best_streak: best_streak, last_solved_on: date)

    current_streak
  end

  def self.new_streak(player, date)
    last_day = player.last_solved_on

    if last_day == date
      player.current_streak # ya resolvió hoy: la racha no cambia
    elsif last_day == date.yesterday
      player.current_streak + 1 # resolvió ayer: suma un día
    else
      1 # primera vez o se cortó la racha: empieza de nuevo
    end
  end
  private_class_method :new_streak
end
