# frozen_string_literal: true

# Solo muestra: la partida la crea GamesController#create (un GET no crea datos).
class DailyCrypticsController < PublicController
  before_action :require_player

  def show
    @cryptic = DailyCryptic.for(Date.current)
    game = @cryptic && current_player.games.find_by(cryptic: @cryptic)
    return redirect_to game_path(game) if game

    @open_game = current_player.games.open.first
  end
end
