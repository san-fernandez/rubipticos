# frozen_string_literal: true

# Elige al azar el críptico de una partida común:
#
#   CrypticPicker.call(player: current_player, difficulty: "medio") # => Cryptic o nil
#
# Tiene que estar activo, no reservado para el Críptico del día (scope regular de P1),
# ser de esa dificultad y no haber sido jugado nunca por el jugador.
# Devuelve nil si no queda ninguno (o si la dificultad no existe).
class CrypticPicker
  def self.call(player:, difficulty:)
    Cryptic.active
           .regular
           .where(difficulty:)
           .where.not(id: player.games.select(:cryptic_id)) # subconsulta SQL, no trae ids a Ruby
           .order(Arel.sql("RANDOM()"))                     # el azar lo resuelve la base
           .first
  end
end
