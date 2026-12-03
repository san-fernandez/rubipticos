# frozen_string_literal: true

require "test_helper"

class PlayerTotalsTest < ActiveSupport::TestCase
  setup do
    @player = players(:pedrito)
    @now = Time.current
  end

  def create_game(cryptic, status:, points:, finished_at: @now)
    Game.create!(player: @player, cryptic: cryptic, status: status, started_at: finished_at - 60,
                 finished_at: finished_at, elapsed_seconds: 60, points: points)
  end

  test "un jugador sin partidas tiene 0 puntos y 0 partidas" do
    assert_equal({ points: 0, games: 0 }, PlayerTotals.for_all([ @player.id ])[@player.id])
  end

  test "suma los puntos de las resueltas y cuenta todas las terminadas" do
    create_game(cryptics(:camisa), status: "solved", points: 144)
    create_game(cryptics(:mate), status: "surrendered", points: 0)

    assert_equal({ points: 144, games: 2 }, PlayerTotals.for_all([ @player.id ])[@player.id])
  end

  test "los puntos respetan el reinicio de la tabla, las partidas no" do
    create_game(cryptics(:camisa), status: "solved", points: 100, finished_at: @now - 2.hours)
    Setting.current.update!(leaderboard_reset_at: @now - 1.hour)

    assert_equal({ points: 0, games: 1 }, PlayerTotals.for_all([ @player.id ])[@player.id])
  end
end
