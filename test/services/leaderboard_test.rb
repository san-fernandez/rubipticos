# frozen_string_literal: true

require "test_helper"

class LeaderboardTest < ActiveSupport::TestCase
  setup do
    # Miércoles 25/11/2026 al mediodía. travel_to fija "ahora" durante el test.
    @now = Time.zone.local(2026, 11, 25, 12, 0, 0)
    travel_to @now
    @ana = Player.create!(name: "Ana")
    @beto = Player.create!(name: "Beto")
  end

  def solve(player, cryptic, points:, seconds: 60, hints: 0, finished_at: @now)
    Game.create!(player: player, cryptic: cryptic, status: "solved", started_at: finished_at - seconds,
                 finished_at: finished_at, elapsed_seconds: seconds, hints_used: hints, points: points)
  end

  def names(rows)
    rows.map { |row| row.name }
  end

  test "ordena por puntos de mayor a menor" do
    solve(@ana, cryptics(:camisa), points: 100)
    solve(@beto, cryptics(:camisa), points: 300)

    rows = Leaderboard.call(tab: "historico")

    assert_equal [ "Beto", "Ana" ], names(rows)
    assert_equal [ 1, 2 ], rows.map { |row| row.position }
  end

  test "en empate de puntos gana el de menor tiempo promedio" do
    solve(@ana, cryptics(:camisa), points: 200, seconds: 100)
    solve(@beto, cryptics(:camisa), points: 200, seconds: 50)

    assert_equal [ "Beto", "Ana" ], names(Leaderboard.call(tab: "historico"))
  end

  test "calcula puntos, resueltos, tiempo promedio y porcentaje sin pistas" do
    solve(@ana, cryptics(:camisa), points: 100, seconds: 100, hints: 0)
    solve(@ana, cryptics(:mate), points: 50, seconds: 200, hints: 1)

    row = Leaderboard.call(tab: "historico").first

    assert_equal 150, row.points
    assert_equal 2, row.solved
    assert_equal 150, row.avg_seconds
    assert_equal 50, row.no_hint_pct
  end

  test "no muestra jugadores bloqueados ni partidas rendidas" do
    solve(players(:bloqueado), cryptics(:camisa), points: 500)
    Game.create!(player: @ana, cryptic: cryptics(:camisa), status: "surrendered", started_at: @now - 60,
                 finished_at: @now, elapsed_seconds: 60, points: 0)

    assert_empty Leaderboard.call(tab: "historico")
  end

  test "solo cuenta las partidas resueltas después del último reinicio" do
    solve(@ana, cryptics(:camisa), points: 100, finished_at: @now - 2.hours)
    solve(@beto, cryptics(:camisa), points: 100, finished_at: @now - 10.minutes)
    Setting.current.update!(leaderboard_reset_at: @now - 1.hour)

    assert_equal [ "Beto" ], names(Leaderboard.call(tab: "historico"))
  end

  test "la pestaña semana solo cuenta las partidas desde el lunes" do
    solve(@ana, cryptics(:camisa), points: 100, finished_at: @now - 7.days)
    solve(@beto, cryptics(:camisa), points: 100, finished_at: @now - 1.day)

    assert_equal [ "Beto" ], names(Leaderboard.call(tab: "semana"))
    assert_equal [ "Ana", "Beto" ].sort, names(Leaderboard.call(tab: "historico")).sort
  end

  test "filtra por dificultad" do
    solve(@ana, cryptics(:mate), points: 500)
    solve(@beto, cryptics(:camisa), points: 100)

    assert_equal [ "Beto" ], names(Leaderboard.call(tab: "historico", difficulty: "medio"))
  end

  test "mejores rachas ordena por racha activa y desempata por mejor racha" do
    carla = Player.create!(name: "Carla")
    @ana.update_columns(current_streak: 2, best_streak: 5, last_solved_on: Date.current)
    @beto.update_columns(current_streak: 4, best_streak: 4, last_solved_on: Date.current - 3) # ya se cortó
    carla.update_columns(current_streak: 2, best_streak: 2, last_solved_on: Date.current.yesterday)

    rows = Leaderboard.call(tab: "rachas")

    assert_equal [ "Ana", "Carla", "Beto" ], names(rows)
    assert_equal [ 2, 2, 0 ], rows.map { |row| row.streak }
  end

  test "una pestaña o dificultad desconocida usa el histórico sin filtro" do
    leaderboard = Leaderboard.new(tab: "inventada", difficulty: "imposible")

    assert_equal "historico", leaderboard.tab
    assert_nil leaderboard.difficulty
  end
end
