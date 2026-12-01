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
end
