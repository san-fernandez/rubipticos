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
end
