# frozen_string_literal: true

require "test_helper"

class TypeScoreTest < ActiveSupport::TestCase
  # Los fixtures (test/fixtures/type_scores.yml) cargan los 13 tipos con 100 puntos.
  setup do
    @type_score = type_scores(:anagrama)
  end

  test "los fixtures tienen una fila por cada tipo del catálogo" do
    assert_equal Cryptic::TYPES.sort, TypeScore.pluck(:cryptic_type).sort
  end

  test "es válido con un tipo del catálogo y 100 puntos" do
    assert @type_score.valid?
  end

  test "acepta los límites de 10 y 1000 puntos" do
    @type_score.points = 10
    assert @type_score.valid?

    @type_score.points = 1000
    assert @type_score.valid?
  end

  test "rechaza puntos fuera del rango de 10 a 1000" do
    @type_score.points = 9
    assert_not @type_score.valid?

    @type_score.points = 1001
    assert_not @type_score.valid?
  end

  test "los puntos tienen que ser un número entero" do
    @type_score.points = 15.5

    assert_not @type_score.valid?
    assert @type_score.errors.of_kind?(:points, :not_an_integer)
  end

  test "el tipo tiene que ser uno de los definidos" do
    @type_score.cryptic_type = "adivinanza"

    assert_not @type_score.valid?
  end

  test "no puede haber dos filas para el mismo tipo" do
    repeated = TypeScore.new(cryptic_type: "oculta", points: 200)

    assert_not repeated.valid?
  end

  test "la base también rechaza puntos fuera de rango" do
    # update_column saltea las validaciones del modelo: así se prueba el check de la base.
    assert_raises(ActiveRecord::StatementInvalid) do
      @type_score.update_column(:points, 5)
    end
  end

  test "points_for devuelve los puntos configurados para el tipo" do
    @type_score.update!(points: 150)

    assert_equal 150, TypeScore.points_for("anagrama")
  end

  test "points_for falla si el tipo no está configurado" do
    @type_score.destroy

    assert_raises(ActiveRecord::RecordNotFound) do
      TypeScore.points_for("anagrama")
    end
  end
end
