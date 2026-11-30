# frozen_string_literal: true

require "test_helper"

# Fixtures: camisa (medio, común), mate (fácil, reservado para el día),
# gato_inactivo (fácil, inactivo). Pedrito no jugó ninguno.
class GamesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @player = players(:pedrito)
  end

  test "sin jugador, elegir dificultad pide primero el nombre" do
    get new_game_path

    assert_redirected_to new_player_path
  end

  test "elegir dificultad muestra los tres botones" do
    sign_in_player(@player)

    get new_game_path

    assert_response :success
    Cryptic::DIFFICULTY_LABELS.each_value do |label|
      assert_select "button", text: label
    end
  end

  test "con una partida abierta, elegir dificultad la retoma" do
    game = @player.games.create!(cryptic: cryptics(:camisa))
    sign_in_player(@player)

    get new_game_path

    assert_redirected_to game_path(game)
  end

  test "elegir medio crea una partida pendiente con un críptico no jugado" do
    sign_in_player(@player)

    assert_difference -> { @player.games.count }, 1 do
      post games_path, params: { difficulty: "medio" }
    end

    game = @player.games.last
    assert game.pending?
    assert_equal cryptics(:camisa), game.cryptic
    assert_redirected_to game_path(game)
  end

  test "si no quedan crípticos de esa dificultad, avisa y no crea nada" do
    sign_in_player(@player)

    assert_no_difference -> { Game.count } do
      post games_path, params: { difficulty: "facil" }
    end

    assert_redirected_to new_game_path
    follow_redirect!
    assert_match "No quedan crípticos de esa dificultad", response.body
  end

  test "con una partida abierta, crear otra la retoma (dos pestañas)" do
    game = @player.games.create!(cryptic: cryptics(:camisa))
    sign_in_player(@player)

    assert_no_difference -> { Game.count } do
      post games_path, params: { difficulty: "medio" }
    end

    assert_redirected_to game_path(game)
  end

  test "la partida pendiente muestra Jugar y no revela el críptico" do
    camisa = cryptics(:camisa)
    game = @player.games.create!(cryptic: camisa)
    sign_in_player(@player)

    get game_path(game)

    assert_response :success
    assert_select "button", text: "Jugar"
    assert_no_match camisa.statement, response.body
    assert_no_match camisa.enumeration, response.body
    assert_no_match camisa.answer, response.body
  end

  test "no se puede ver la partida de otro jugador" do
    other_game = players(:bloqueado).games.create!(cryptic: cryptics(:camisa))
    sign_in_player(@player)

    get game_path(other_game)

    assert_response :not_found
  end
end
