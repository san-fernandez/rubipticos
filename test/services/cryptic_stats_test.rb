# frozen_string_literal: true

require "test_helper"

class CrypticStatsTest < ActiveSupport::TestCase
  setup do
    @cryptic = cryptics(:camisa)
    @start = Time.zone.local(2026, 11, 20, 10, 0, 0)
  end

  def create_game(player:, status:, seconds: 100)
    attributes = { player: player, cryptic: @cryptic, status: status }
    if status != "pending"
      attributes[:started_at] = @start
    end
    if status == "solved" || status == "surrendered"
      attributes[:finished_at] = @start + seconds
      attributes[:elapsed_seconds] = seconds
    end
    Game.create!(attributes)
  end

  test "un críptico que nadie jugó tiene 0 partidas y sin promedios" do
    assert_equal({ plays: 0, solved_pct: nil, avg_seconds: nil }, CrypticStats.call(@cryptic))
  end

  test "cuenta las partidas terminadas, el porcentaje resuelto y el tiempo de las resueltas" do
    create_game(player: Player.create!(name: "Uno"), status: "solved", seconds: 100)
    create_game(player: Player.create!(name: "Dos"), status: "solved", seconds: 200)
    create_game(player: Player.create!(name: "Tres"), status: "surrendered", seconds: 999)
    create_game(player: Player.create!(name: "Cuatro"), status: "surrendered", seconds: 999)

    assert_equal({ plays: 4, solved_pct: 50, avg_seconds: 150 }, CrypticStats.call(@cryptic))
  end

  test "las partidas abiertas no cuentan" do
    create_game(player: Player.create!(name: "Uno"), status: "playing")
    create_game(player: Player.create!(name: "Dos"), status: "pending")

    assert_equal 0, CrypticStats.call(@cryptic)[:plays]
  end

  test "si nadie lo resolvió, el tiempo promedio queda vacío" do
    create_game(player: Player.create!(name: "Uno"), status: "surrendered")

    assert_equal({ plays: 1, solved_pct: 0, avg_seconds: nil }, CrypticStats.call(@cryptic))
  end

  test "for_all devuelve las estadísticas de varios crípticos de una vez" do
    create_game(player: Player.create!(name: "Uno"), status: "solved")

    stats = CrypticStats.for_all([ @cryptic.id, cryptics(:mate).id ])

    assert_equal 1, stats[@cryptic.id][:plays]
    assert_nil stats[cryptics(:mate).id]
  end
end
