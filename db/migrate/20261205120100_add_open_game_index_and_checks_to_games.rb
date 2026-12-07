# frozen_string_literal: true

# - Una sola partida abierta (pendiente o en juego) por jugador: así un doble
#   click en "Jugar" no crea dos partidas.
# - Puntos y tiempo nunca negativos.
class AddOpenGameIndexAndChecksToGames < ActiveRecord::Migration[8.1]
  def change
    add_index :games, :player_id, unique: true, where: "status IN ('pending', 'playing')",
                                  name: "index_games_on_player_id_open"
    add_check_constraint :games, "points >= 0", name: "games_points_not_negative_check"
    add_check_constraint :games, "elapsed_seconds IS NULL OR elapsed_seconds >= 0", name: "games_elapsed_seconds_not_negative_check"
  end
end
