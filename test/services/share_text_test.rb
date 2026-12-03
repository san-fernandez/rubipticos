# frozen_string_literal: true

require "test_helper"

class ShareTextTest < ActiveSupport::TestCase
  URL = "https://rubipticos.test/"

  setup do
    @player = players(:pedrito)
    @player.update_columns(current_streak: 4, last_solved_on: Date.current)
  end

  def create_game(hints_used: 1, daily: false, seconds: 240)
    now = Time.current
    Game.create!(player: @player, cryptic: cryptics(:camisa), status: "solved", started_at: now - seconds,
                 finished_at: now, elapsed_seconds: seconds, hints_used: hints_used, points: 144, daily: daily)
  end

  test "arma el texto con dificultad, tiempo, pistas, puntos, racha y link" do
    text = ShareText.call(game: create_game, url: URL)

    assert_equal "Resolví un críptico medio en Rubípticos en 4:00 con 1 pista.\n" \
                 "144 puntos · Racha: 4 días\n" \
                 "¿Te animás? #{URL}", text
  end

  test "no revela la respuesta" do
    text = ShareText.call(game: create_game, url: URL)

    # /.../i busca sin distinguir mayúsculas: no aparece ni "CAMISA" ni "camisa".
    assert_no_match(/camisa/i, text)
  end

  test "dice si era el Críptico del día y si fue sin pistas" do
    text = ShareText.call(game: create_game(hints_used: 0, daily: true), url: URL)

    assert_includes text, "el Críptico del día"
    assert_includes text, "sin pistas"
  end

  test "desde la hora muestra el tiempo con horas, igual que la partida" do
    text = ShareText.call(game: create_game(seconds: 3847), url: URL)

    assert_includes text, "en 1:04:07"
  end
end
