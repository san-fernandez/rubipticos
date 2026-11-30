# frozen_string_literal: true

# Flujo de una partida común: elegir dificultad, ver la partida y (en los
# próximos pasos) jugar, responder, pedir pistas y rendirse.
# Controlador fino: las reglas están en Game y la elección en CrypticPicker.
class GamesController < PublicController
  before_action :require_player
  before_action :redirect_to_open_game, only: %i[new create]
  before_action :set_game, only: :show

  def new; end

  def create
    cryptic = CrypticPicker.call(player: current_player, difficulty: params.expect(:difficulty))
    return redirect_to new_game_path, alert: "No quedan crípticos de esa dificultad para vos. Probá con otra." unless cryptic

    redirect_to game_path(current_player.games.create!(cryptic:))
  end

  def show; end

  private

  # Una sola partida abierta a la vez: si hay una pendiente o en juego, se retoma.
  # También en create, por si mandan el formulario desde otra pestaña.
  def redirect_to_open_game
    open_game = current_player.games.open.first
    redirect_to game_path(open_game) if open_game
  end

  # Seguridad: solo partidas del jugador actual. La de otro por URL da 404.
  def set_game
    @game = current_player.games.includes(:cryptic).find(params[:id])
  end
end
