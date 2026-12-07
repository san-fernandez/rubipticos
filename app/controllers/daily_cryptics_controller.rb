# frozen_string_literal: true

class DailyCrypticsController < PublicController
  before_action :require_player

  def show
    @cryptic = DailyCryptic.for(Date.current)
    game = @cryptic && current_player.games.find_by(cryptic: @cryptic)
    return redirect_to game_path(game) if game&.daily?

    # Lo jugó como críptico común antes de que el admin lo reservara.
    @played_before = game

    @open_game = current_player.games.open.first
  end
end
