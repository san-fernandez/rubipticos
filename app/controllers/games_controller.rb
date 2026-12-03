# frozen_string_literal: true

class GamesController < PublicController
  before_action :require_player
  before_action :redirect_to_open_game, only: %i[new create]
  before_action :set_game, only: %i[show start guess hint surrender]

  rescue_from Game::NotPlayable do |error|
    redirect_to game_path(@game), alert: error.message
  end

  def new; end

  def create
    return create_daily if params[:daily].present?

    cryptic = CrypticPicker.call(player: current_player, difficulty: params.expect(:difficulty))
    return redirect_to new_game_path, alert: "No quedan crípticos de esa dificultad para vos. Probá con otra." unless cryptic

    redirect_to game_path(current_player.games.create!(cryptic:))
  end

  def show; end

  # Post/Redirect/Get: recargar la página no reenvía el formulario.
  def start
    @game.start!
    redirect_to game_path(@game)
  end

  def guess
    result = @game.guess!(answer_param)
    redirect_to game_path(@game), alert: guess_alert(result)
  end

  def hint
    @game.hint!
    redirect_to game_path(@game)
  end

  def surrender
    @game.surrender!
    redirect_to game_path(@game)
  end

  private

  # El críptico lo elige el servidor; si ya lo jugó (otra pestaña), muestra esa partida.
  def create_daily
    cryptic = DailyCryptic.for(Date.current)
    return redirect_to daily_path unless cryptic

    game = current_player.games.find_by(cryptic:) || current_player.games.create!(cryptic:, daily: true)
    redirect_to game_path(game)
  end

  # Sin params.expect: rechaza el vacío con un 400, y vacío no consume intento.
  def answer_param
    answer = params[:answer]
    answer.is_a?(String) ? answer : ""
  end

  # Acertar o agotar los intentos no lleva aviso: lo muestra la partida.
  def guess_alert(result)
    case result
    when :empty then "Escribí una respuesta."
    when :wrong then "No es correcta. Te quedan #{helpers.pluralize(@game.attempts_left, 'intento', plural: 'intentos')}."
    end
  end

  # Una sola partida abierta a la vez; en create, por si llega de otra pestaña.
  def redirect_to_open_game
    open_game = current_player.games.open.first
    redirect_to game_path(open_game) if open_game
  end

  # Solo partidas del jugador actual: la de otro por URL da 404.
  def set_game
    @game = current_player.games.includes(:cryptic).find(params[:id])
  end
end
