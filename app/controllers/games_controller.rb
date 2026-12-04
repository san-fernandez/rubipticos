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

  def guess_alert(result)
    case result
    when :empty then "Escribí una respuesta."
    when :wrong then "No es correcta. Te quedan #{helpers.pluralize(@game.attempts_left, 'intento', plural: 'intentos')}."
    end
  end

  def redirect_to_open_game
    open_game = current_player.games.open.first
    redirect_to game_path(open_game) if open_game
  end

  def set_game
    @game = current_player.games.includes(:cryptic).find(params[:id])
  end
end
