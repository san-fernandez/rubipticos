# frozen_string_literal: true

require "test_helper"

class GamesHelperTest < ActionView::TestCase
  def game_with(cryptic, hints_used:) = Game.new(cryptic:, hints_used:)

  test "format_seconds usa el mismo formato que el cronómetro" do
    assert_equal "0:00", format_seconds(0)
    assert_equal "0:07", format_seconds(7)
    assert_equal "4:07", format_seconds(247)
    assert_equal "59:59", format_seconds(3599)
    assert_equal "1:04:07", format_seconds(3847)
  end

  test "sin la pista 2 el enunciado no tiene marcas" do
    html = highlighted_statement(game_with(cryptics(:camisa), hints_used: 1))

    assert_equal "Mi metido en el hogar da una prenda", html
  end

  test "con la pista 2 se marca solo la definición" do
    html = highlighted_statement(game_with(cryptics(:camisa), hints_used: 2))

    assert_equal 'Mi metido en el hogar da <mark class="text-bg-warning">una prenda</mark>', html
  end

  test "con la pista 3 se marcan también el indicador y el material" do
    html = highlighted_statement(game_with(cryptics(:camisa), hints_used: 3))

    assert_equal '<mark class="text-bg-success">Mi</mark> <mark class="text-bg-info">metido en</mark> ' \
                 '<mark class="text-bg-success">el hogar</mark> da <mark class="text-bg-warning">una prenda</mark>',
                 html
  end

  test "un fragmento repetido se marca donde no pisa otra marca (cr-026)" do
    cryptic = Cryptic.new(statement: "Calcio y hierro para el desayuno porteño",
                          definitions: [ "el desayuno porteño" ], indicators: [ "y" ], material: [ "Calcio", "hierro" ])

    html = highlighted_statement(game_with(cryptic, hints_used: 3))

    assert_includes html, 'Calcio</mark> <mark class="text-bg-info">y</mark> <mark'
    assert_includes html, '<mark class="text-bg-warning">el desayuno porteño</mark>'
  end

  test "el HTML del enunciado se escapa y las marcas siguen funcionando" do
    cryptic = Cryptic.new(statement: "<b>Ojo</b> da una prenda", definitions: [ "una prenda" ])

    html = highlighted_statement(game_with(cryptic, hints_used: 2))

    assert_equal '&lt;b&gt;Ojo&lt;/b&gt; da <mark class="text-bg-warning">una prenda</mark>', html
  end

  test "un fragmento que no está en el enunciado se ignora" do
    html = highlight("Mi metido en el hogar", [ [ "zapato", "x" ], [ "", "y" ] ])

    assert_equal "Mi metido en el hogar", html
  end

  test "el título de la partida rendida depende de cómo terminó" do
    assert_equal "Te rendiste", surrendered_title(Game.new(attempts_count: 2))
    assert_equal "Se terminaron los intentos", surrendered_title(Game.new(attempts_count: Game::MAX_ATTEMPTS))
  end

  test "la pista 3 de una doble definición avisa que no hay indicador ni material" do
    text = hint_text(game_with(cryptics(:gato_inactivo), hints_used: 3), :indicators_and_material)

    assert_match "no hay", text
  end

  test "la pista de ayuda avisa si el críptico no tiene ayuda" do
    cryptic = cryptics(:mate)
    cryptic.help = nil

    assert_equal "este críptico no tiene una ayuda extra.", hint_text(game_with(cryptic, hints_used: 4), :help)
  end
end
