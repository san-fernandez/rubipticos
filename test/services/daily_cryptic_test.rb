# frozen_string_literal: true

require "test_helper"

# Fixtures: mate (reservado para el día), camisa (común) y gato_inactivo.
class DailyCrypticTest < ActiveSupport::TestCase
  setup do
    @date = Date.new(2026, 12, 3)
  end

  test "la misma fecha da siempre el mismo críptico" do
    cryptics(:camisa).update!(daily_candidate: true)

    assert_equal DailyCryptic.for(@date), DailyCryptic.for(@date)
  end

  test "elige solo entre los reservados activos" do
    cryptics(:gato_inactivo).update_columns(daily_candidate: true)

    assert_equal cryptics(:mate), DailyCryptic.for(@date)
    assert_equal cryptics(:mate), DailyCryptic.for(@date + 1)
  end

  test "con dos reservados, dos días seguidos dan crípticos distintos" do
    cryptics(:camisa).update!(daily_candidate: true)

    assert_not_equal DailyCryptic.for(@date), DailyCryptic.for(@date + 1)
  end

  test "sin reservados activos devuelve nil" do
    cryptics(:mate).update!(daily_candidate: false)

    assert_nil DailyCryptic.for(@date)
  end
end
