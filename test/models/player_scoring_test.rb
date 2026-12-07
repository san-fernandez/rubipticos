# frozen_string_literal: true

require "test_helper"

class PlayerScoringTest < ActiveSupport::TestCase
  setup do
    @player = players(:pedrito)
  end

  test "sin crípticos resueltos la racha efectiva es 0" do
    assert_equal 0, @player.effective_streak
  end

  test "si resolvió hoy o ayer, la racha efectiva es la guardada" do
    travel_to Date.new(2026, 11, 20) do
      @player.update_columns(current_streak: 4, last_solved_on: Date.current)
      assert_equal 4, @player.effective_streak

      @player.update_columns(last_solved_on: Date.current.yesterday)
      assert_equal 4, @player.effective_streak
    end
  end

  test "si el último día resuelto es anterior a ayer, la racha se cortó" do
    travel_to Date.new(2026, 11, 20) do
      @player.update_columns(current_streak: 4, last_solved_on: Date.new(2026, 11, 18))

      assert_equal 0, @player.effective_streak
    end
  end

  test "la insignia es la más alta que alcanzó con su mejor racha" do
    assert_nil @player.streak_badge

    @player.best_streak = 3
    assert_equal "En racha", @player.streak_badge

    @player.best_streak = 13
    assert_equal "Constante", @player.streak_badge

    @player.best_streak = 45
    assert_equal "Leyenda", @player.streak_badge
  end

  test "la próxima insignia es la primera que todavía no alcanzó" do
    assert_equal [ 3, "En racha" ], @player.next_badge

    @player.best_streak = 8
    assert_equal [ 14, "Imparable" ], @player.next_badge

    @player.best_streak = 30
    assert_nil @player.next_badge
  end

  test "los puntos totales suman las partidas resueltas desde el último reinicio" do
    now = Time.current
    Game.create!(player: @player, cryptic: cryptics(:camisa), status: "solved", started_at: now - 3.hours,
                 finished_at: now - 2.hours, elapsed_seconds: 3600, points: 100)
    Game.create!(player: @player, cryptic: cryptics(:mate), status: "solved", started_at: now - 70,
                 finished_at: now - 10, elapsed_seconds: 60, points: 40)
    Game.create!(player: @player, cryptic: cryptics(:gato_inactivo), status: "surrendered", started_at: now - 70,
                 finished_at: now - 10, elapsed_seconds: 60, points: 0)

    assert_equal 140, @player.total_points

    Setting.current.update!(leaderboard_reset_at: now - 1.hour)
    assert_equal 40, @player.total_points
  end
end
