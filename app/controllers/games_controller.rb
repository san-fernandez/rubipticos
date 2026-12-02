# frozen_string_literal: true

# Flujo de una partida común: elegir dificultad, ver la partida y (en los
# próximos pasos) jugar, responder, pedir pistas y rendirse.
# Controlador fino: las reglas están en Game y la elección en CrypticPicker.
class GamesController < PublicController
  before_action :require_player
  before_action :redirect_to_open_game, only: %i[new create]
  before_action :set_game, only: %i[show start guess hint surrender]

  # Una acción que el estado no permite (por ejemplo, Jugar en una partida
  # terminada) vuelve a la partida con el motivo, en lugar de mostrar un error.
  rescue_from Game::NotPlayable do |error|
    redirect_to game_path(@game), alert: error.message
  end

  def new; end

  def create
    cryptic = CrypticPicker.call(player: current_player, difficulty: params.expect(:difficulty))
    return redirect_to new_game_path, alert: "No quedan crípticos de esa dificultad para vos. Probá con otra." unless cryptic

    redirect_to game_path(current_player.games.create!(cryptic:))
  end

  def show; end

  # Botón Jugar: arranca el reloj en el servidor y vuelve a la partida
  # (Post/Redirect/Get: recargar la página no reenvía el formulario).
  def start
    @game.start!
    redirect_to game_path(@game)
  end

  # Un intento de respuesta. La comparación la hace el modelo; acá solo se elige el aviso.
  def guess
    result = @game.guess!(answer_param)
    redirect_to game_path(@game), alert: guess_alert(result)
  end

  # Siguiente pista, en el orden fijo de Game::HINTS.
  def hint
    @game.hint!
    redirect_to game_path(@game)
  end

  # Botón Rendirse: la partida termina con 0 puntos y se muestra la respuesta.
  def surrender
    @game.surrender!
    redirect_to game_path(@game)
  end

  private

  # La respuesta siempre llega al modelo como String. Si alguien manda a mano
  # answer[]=... o answer[x]=..., se trata como vacía. No se usa params.expect
  # porque rechaza el texto vacío con un 400, y vacío es un caso válido (no consume intento).
  def answer_param
    answer = params[:answer]
    answer.is_a?(String) ? answer : ""
  end

  # Acertar o agotar los intentos no lleva aviso: lo dice la pantalla de la partida.
  def guess_alert(result)
    case result
    when :empty then "Escribí una respuesta."
    when :wrong then "No es correcta. Te quedan #{helpers.pluralize(@game.attempts_left, 'intento', plural: 'intentos')}."
    end
  end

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
