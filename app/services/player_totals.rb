# frozen_string_literal: true

# Puntos y cantidad de partidas de varios jugadores, para el listado de jugadores
# del admin. Lo usa Admin::PlayersController (app/controllers/admin/players_controller.rb):
#
#   PlayerTotals.for_all([ 1, 2 ]) # => { 1 => { points: 340, games: 5 }, 2 => { points: 0, games: 0 } }
#
# Son dos consultas agrupadas por jugador para toda la página, en lugar de dos
# por cada fila (evita N+1).
# - Puntos: los mismos que la tabla de posiciones (resueltas desde el último reinicio).
# - Partidas: todas las terminadas (resueltas o rendidas), sin importar el reinicio.
class PlayerTotals
  def self.for_all(player_ids)
    games = Game.where(player_id: player_ids)
    points_by_player = Leaderboard.counted_games(games).group(:player_id).sum(:points)
    games_by_player = games.finished.group(:player_id).count

    # index_with arma un Hash usando cada id como clave y lo que devuelve el bloque como valor.
    player_ids.index_with do |player_id|
      { points: points_by_player.fetch(player_id, 0), games: games_by_player.fetch(player_id, 0) }
    end
  end
end
