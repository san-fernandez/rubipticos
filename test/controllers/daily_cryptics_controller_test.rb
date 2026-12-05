# frozen_string_literal: true

require "test_helper"

class DailyCrypticsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @player = players(:pedrito)
  end

  test "sin jugador pide primero el nombre" do
    get daily_path

    assert_redirected_to new_player_path
  end

  test "muestra el botón para jugarlo sin crear ninguna partida" do
    sign_in_player(@player)

    assert_no_difference -> { Game.count } do
      get daily_path
    end

    assert_response :success
    assert_select "form[action='#{games_path}'] input[name='daily']"
    assert_select "button", text: "Jugar el Críptico del día"
    assert_no_match cryptics(:mate).statement, response.body
  end

  test "si ya tiene la partida del día, va a ella" do
    game = @player.games.create!(cryptic: cryptics(:mate), daily: true)
    sign_in_player(@player)

    get daily_path

    assert_redirected_to game_path(game)
  end

  test "con otra partida abierta, ofrece terminarla en lugar del botón" do
    game = @player.games.create!(cryptic: cryptics(:camisa))
    sign_in_player(@player)

    get daily_path

    assert_select "a[href='#{game_path(game)}']", text: "Ir a mi partida"
    assert_select "button", text: "Jugar el Críptico del día", count: 0
  end

  test "sin reservados avisa que hoy no hay" do
    cryptics(:mate).update!(daily_candidate: false)
    sign_in_player(@player)

    get daily_path

    assert_response :success
    assert_match "Hoy no hay Críptico del día", response.body
  end

  test "si jugó el del día como críptico común antes de que lo reservaran, se lo avisa" do
    game = @player.games.create!(cryptic: cryptics(:mate))
    game.start!
    game.surrender!
    sign_in_player(@player)

    get daily_path

    assert_response :success
    assert_match "ya lo jugaste antes como uno común", response.body
    assert_select "button", text: "Jugar el Críptico del día", count: 0
  end
end
