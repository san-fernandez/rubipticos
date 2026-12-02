# frozen_string_literal: true

require "test_helper"

class DifficultySettingTest < ActiveSupport::TestCase
  # Los fixtures (test/fixtures/difficulty_settings.yml) cargan las 3 dificultades.
  setup do
    @setting = difficulty_settings(:medio)
  end

  test "los fixtures tienen los valores iniciales del enunciado" do
    assert_equal BigDecimal("2"), @setting.multiplier
    assert_equal 180, @setting.reference_seconds
    assert @setting.valid?
  end

  test "el multiplicador tiene que ser mayor que 0" do
    @setting.multiplier = 0
    assert_not @setting.valid?

    @setting.multiplier = -1
    assert_not @setting.valid?

    @setting.multiplier = 0.5
    assert @setting.valid?
  end

  test "el multiplicador puede ser como máximo 5" do
    @setting.multiplier = 5
    assert @setting.valid?

    @setting.multiplier = 5.01
    assert_not @setting.valid?
  end

  test "el tiempo de referencia tiene que ser un entero positivo" do
    @setting.reference_seconds = 0
    assert_not @setting.valid?

    @setting.reference_seconds = 30.5
    assert_not @setting.valid?
  end

  test "la dificultad tiene que ser una de las definidas" do
    @setting.difficulty = "imposible"

    assert_not @setting.valid?
  end

  test "no puede haber dos filas para la misma dificultad" do
    repeated = DifficultySetting.new(difficulty: "medio", multiplier: 3, reference_seconds: 180)

    assert_not repeated.valid?
  end

  test "la base también rechaza un multiplicador mayor que 5" do
    # update_column saltea las validaciones del modelo: así se prueba el check de la base.
    assert_raises(ActiveRecord::StatementInvalid) do
      @setting.update_column(:multiplier, 6)
    end
  end

  test "for_difficulty devuelve la configuración de esa dificultad" do
    assert_equal @setting, DifficultySetting.for_difficulty("medio")
  end

  test "for_difficulty falla si la dificultad no está configurada" do
    @setting.destroy

    assert_raises(ActiveRecord::RecordNotFound) do
      DifficultySetting.for_difficulty("medio")
    end
  end

  test "los valores iniciales cubren todas las dificultades" do
    assert_equal Cryptic::DIFFICULTIES.sort, DifficultySetting::DEFAULTS.keys.sort
  end
end
