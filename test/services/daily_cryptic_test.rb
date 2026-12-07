# frozen_string_literal: true

require "test_helper"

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

  test "el de hoy no cambia aunque el admin reserve o libere otros durante el día" do
    cryptics(:camisa).update!(daily_candidate: true)
    today = DailyCryptic.for(@date)

    (Cryptic.daily_candidates.to_a - [ today ]).each { |cryptic| cryptic.update!(daily_candidate: false) }
    cryptics(:gato_inactivo).update_columns(active: true, daily_candidate: true)

    assert_equal today, DailyCryptic.for(@date)
  end

  test "no repite un críptico hasta haber usado todos los reservados" do
    cryptics(:camisa).update!(daily_candidate: true)

    first_two = [ DailyCryptic.for(@date), DailyCryptic.for(@date + 1) ]

    assert_equal 2, first_two.uniq.size
    assert_equal first_two.first, DailyCryptic.for(@date + 2), "vuelve el que hace más tiempo que no sale"
  end

  test "guarda la elección de cada fecha" do
    assert_difference -> { DailyPick.count }, 1 do
      2.times { DailyCryptic.for(@date) }
    end
  end
end
