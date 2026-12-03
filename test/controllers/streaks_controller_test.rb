# frozen_string_literal: true

require "test_helper"

class StreaksControllerTest < ActionDispatch::IntegrationTest
  test "sin jugador pide elegir un nombre" do
    get streak_path

    assert_redirected_to new_player_path
  end

  test "muestra la racha, los puntos y las partidas terminadas" do
    player = players(:pedrito)
    player.update_columns(current_streak: 3, best_streak: 3, last_solved_on: Date.current)
    now = Time.current
    Game.create!(player: player, cryptic: cryptics(:camisa), status: "solved", started_at: now - 240,
                 finished_at: now, elapsed_seconds: 240, hints_used: 1, points: 144)
    sign_in_player(player)

    get streak_path

    assert_response :success
    assert_select "body", /3 días/
    assert_select "body", /En racha/
    assert_select "tbody tr", 1
    assert_select "tbody", /144/
  end

  test "no muestra en el historial las partidas que siguen abiertas" do
    player = players(:pedrito)
    Game.create!(player: player, cryptic: cryptics(:camisa), status: "playing", started_at: Time.current)
    sign_in_player(player)

    get streak_path

    assert_response :success
    assert_select "tbody tr", 0
  end

  test "distingue entre rendirse y quedarse sin intentos" do
    player = players(:pedrito)
    now = Time.current
    Game.create!(player: player, cryptic: cryptics(:camisa), status: "surrendered", started_at: now - 60,
                 finished_at: now, elapsed_seconds: 60, attempts_count: 5, points: 0)
    sign_in_player(player)

    get streak_path

    assert_select "tbody", /Se terminaron los intentos/
  end
end
