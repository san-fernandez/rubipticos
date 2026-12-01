# frozen_string_literal: true

require "test_helper"

class ShareTextTest < ActiveSupport::TestCase
  # Todavía no existe el modelo Game (es de la Persona 2). Mientras tanto se usa
  # una partida de prueba que responde a los mismos métodos que usa ShareText.
  FakeGame = Struct.new(:cryptic, :player, :elapsed_seconds, :hints_used, :points, :daily, keyword_init: true) do
    def daily?
      daily
    end
  end

  URL = "https://rubipticos.test/"

  setup do
    @player = players(:pedrito)
    @player.update_columns(current_streak: 4, last_solved_on: Date.current)
  end

  def build_game(hints_used: 1, daily: false)
    FakeGame.new(cryptic: cryptics(:camisa), player: @player, elapsed_seconds: 240,
                 hints_used: hints_used, points: 144, daily: daily)
  end

  test "arma el texto con dificultad, tiempo, pistas, puntos, racha y link" do
    text = ShareText.call(game: build_game, url: URL)

    assert_equal "Resolví un críptico medio en Rubípticos en 4:00 con 1 pista.\n" \
                 "144 puntos · Racha: 4 días\n" \
                 "¿Te animás? #{URL}", text
  end

  test "no revela la respuesta" do
    text = ShareText.call(game: build_game, url: URL)

    # /.../i busca sin distinguir mayúsculas: no aparece ni "CAMISA" ni "camisa".
    assert_no_match(/camisa/i, text)
  end

  test "dice si era el Críptico del día y si fue sin pistas" do
    text = ShareText.call(game: build_game(hints_used: 0, daily: true), url: URL)

    assert_includes text, "el Críptico del día"
    assert_includes text, "sin pistas"
  end
end
