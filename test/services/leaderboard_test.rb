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

  # Crea TOP + 1 jugadores con puntos decrecientes: Jugador1 tiene 1000 y
  # Jugador21 tiene 980, así el 21 queda solo en la segunda página.
  def create_players_with_decreasing_points
    players = []
    (1..Leaderboard::TOP + 1).each do |number|
      player = Player.create!(name: "Jugador#{number}")
      solve(player, cryptics(:camisa), points: 1001 - number)
      players << player
    end
    players
  end

  test "cada página trae solo TOP filas y las posiciones siguen en la página 2" do
    create_players_with_decreasing_points

    first_page = Leaderboard.call(tab: "historico")
    second_page = Leaderboard.call(tab: "historico", page: 2)

    assert_equal Leaderboard::TOP, first_page.size
    assert_equal [ "Jugador21" ], names(second_page)
    assert_equal [ 21 ], second_page.map { |row| row.position }
  end

  test "una página inexistente o inválida se corrige a la primera o a la última" do
    create_players_with_decreasing_points

    assert_equal [ "Jugador21" ], names(Leaderboard.call(tab: "historico", page: 99))
    assert_equal Leaderboard::TOP, Leaderboard.call(tab: "historico", page: "abc").size
    assert_equal Leaderboard::TOP, Leaderboard.call(tab: "historico", page: -3).size
  end

  test "total_count y total_pages cuentan a todos los jugadores de la tabla" do
    create_players_with_decreasing_points

    leaderboard = Leaderboard.new(tab: "historico")

    assert_equal Leaderboard::TOP + 1, leaderboard.total_count
    assert_equal 2, leaderboard.total_pages
  end

  test "row_for devuelve la posición real aunque el jugador no esté en la página" do
    players = create_players_with_decreasing_points

    row = Leaderboard.new(tab: "historico").row_for(players.last)

    assert_equal 21, row.position
    assert_equal 980, row.points
  end

  test "row_for devuelve nil si el jugador no está en la tabla" do
    assert_nil Leaderboard.new(tab: "historico").row_for(@ana)
    assert_nil Leaderboard.new(tab: "historico").row_for(nil)
  end

  test "row_for en mejores rachas usa el mismo orden que la tabla" do
    carla = Player.create!(name: "Carla")
    @ana.update_columns(current_streak: 2, best_streak: 5, last_solved_on: Date.current)
    @beto.update_columns(current_streak: 4, best_streak: 4, last_solved_on: Date.current - 3) # ya se cortó
    carla.update_columns(current_streak: 2, best_streak: 2, last_solved_on: Date.current.yesterday)

    leaderboard = Leaderboard.new(tab: "rachas")

    assert_equal 1, leaderboard.row_for(@ana).position
    assert_equal 2, leaderboard.row_for(carla).position
    assert_equal 3, leaderboard.row_for(@beto).position
  end
end
