# frozen_string_literal: true

require "test_helper"

# Fixtures de cryptics.yml: camisa (medio, común), mate (fácil, reservado
# para el día) y gato_inactivo (fácil, inactivo).
class CrypticPickerTest < ActiveSupport::TestCase
  setup do
    @player = players(:pedrito)
  end

  def pick(difficulty) = CrypticPicker.call(player: @player, difficulty:)

  test "devuelve un críptico activo y común de la dificultad pedida" do
    assert_equal cryptics(:camisa), pick("medio")
  end

  test "no devuelve un críptico que el jugador ya jugó" do
    @player.games.create!(cryptic: cryptics(:camisa))

    assert_nil pick("medio")
  end

  test "la partida de otro jugador no le saca el críptico" do
    players(:bloqueado).games.create!(cryptic: cryptics(:camisa))

    assert_equal cryptics(:camisa), pick("medio")
  end

  test "no devuelve reservados para el día ni inactivos" do
    assert_nil pick("facil")
  end

  test "sin la reserva del día, el críptico vuelve a salir" do
    cryptics(:mate).update_columns(daily_candidate: false)

    assert_equal cryptics(:mate), pick("facil")
  end

  test "activado, el críptico vuelve a salir" do
    cryptics(:gato_inactivo).update_columns(active: true)

    assert_equal cryptics(:gato_inactivo), pick("facil")
  end

  test "una dificultad inexistente devuelve nil" do
    assert_nil pick("dificilisimo")
  end
end
