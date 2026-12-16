# frozen_string_literal: true

require "test_helper"

class LeaderboardsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @now = Time.current
  end

  def solve(player, cryptic, points:)
    Game.create!(player: player, cryptic: cryptic, status: "solved", started_at: @now - 60,
                 finished_at: @now, elapsed_seconds: 60, points: points)
  end

  test "es pública: se ve sin haber elegido nombre" do
    solve(Player.create!(name: "Ana"), cryptics(:camisa), points: 100)

    get leaderboard_path

    assert_response :success
    assert_select "tbody tr", 1
    assert_select "tbody", /Ana/
  end

  test "muestra cada pestaña" do
    Leaderboard::TABS.each do |tab|
      get leaderboard_path(tab: tab)

      assert_response :success
    end
  end

  test "resalta al jugador actual" do
    solve(players(:pedrito), cryptics(:camisa), points: 100)
    sign_in_player(players(:pedrito))

    get leaderboard_path

    assert_select "tr.table-warning", /Pedrito/
  end

  test "si el jugador actual no está en el top 20, muestra su posición al pie" do
    (1..Leaderboard::TOP).each do |number|
      solve(Player.create!(name: "Jugador#{number}"), cryptics(:camisa), points: 1000)
    end
    solve(players(:pedrito), cryptics(:camisa), points: 10)
    sign_in_player(players(:pedrito))

    get leaderboard_path

    assert_select "tbody tr", Leaderboard::TOP
    assert_select "tfoot tr.table-warning", /21/
  end

  test "la segunda página muestra los jugadores que no entran en la primera" do
    (1..Leaderboard::TOP + 1).each do |number|
      solve(Player.create!(name: "Jugador#{number}"), cryptics(:camisa), points: 1001 - number)
    end

    get leaderboard_path(page: 2)

    assert_response :success
    assert_select "tbody tr", 1
    assert_select "tbody", /Jugador21/
  end

  test "si el jugador actual está en otra página, aparece resaltado solo en la suya" do
    (1..Leaderboard::TOP).each do |number|
      solve(Player.create!(name: "Jugador#{number}"), cryptics(:camisa), points: 1000)
    end
    solve(players(:pedrito), cryptics(:camisa), points: 10)
    sign_in_player(players(:pedrito))

    get leaderboard_path(page: 2)

    assert_select "tbody tr.table-warning", /Pedrito/
    assert_select "tfoot", 0
  end
end
