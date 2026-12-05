# frozen_string_literal: true

# Tabla de posiciones. Devuelve TODAS las filas ordenadas; el controlador
# muestra las primeras 20 y busca ahí la posición del jugador actual.
#
#   Leaderboard.call(tab: "semana", difficulty: "medio") # => [Row, Row, ...]
#
# Pestañas:
# - "semana" e "historico": ordenan por puntos y, en empate, por menor tiempo
#   promedio. Se pueden filtrar por dificultad.
# - "rachas": ordena por racha activa y, en empate, por mejor racha.
#
# Solo cuentan las partidas resueltas después del último reinicio de la tabla,
# y los jugadores bloqueados no aparecen.
class Leaderboard
  TABS = %w[semana historico rachas].freeze
  DEFAULT_TAB = "historico"
  TOP = 20

  # Una fila de la tabla. Struct arma una clase chica que solo guarda estos datos.
  Row = Struct.new(:position, :player_id, :name, :points, :solved, :avg_seconds, :no_hint_pct,
                   :streak, :best_streak, :badge, keyword_init: true)

  attr_reader :tab, :difficulty

  def self.call(tab:, difficulty: nil)
    new(tab: tab, difficulty: difficulty).rows
  end

  # Partidas que cuentan para la tabla: resueltas y posteriores al último reinicio.
  # Reiniciar no borra nada: solo guarda la fecha (Setting#leaderboard_reset_at).
  # También lo usa Player#total_points, así los dos cuentan igual.
  def self.counted_games(games)
    games = games.solved
    reset_at = Setting.current.leaderboard_reset_at
    games = games.where(finished_at: reset_at..) if reset_at
    games
  end

  # Si llega una pestaña o dificultad que no existe (por ejemplo, escrita a
  # mano en la URL), se usa la pestaña por defecto y sin filtro.
  def initialize(tab:, difficulty: nil)
    @tab = TABS.include?(tab) ? tab : DEFAULT_TAB
    @difficulty = Cryptic::DIFFICULTIES.include?(difficulty) ? difficulty : nil
  end

  def rows
    if tab == "rachas"
      streak_rows
    else
      points_rows
    end
  end

  def points_tab?
    tab != "rachas"
  end

  private

  # Filtros encadenados sobre las mismas partidas: reinicio, bloqueados,
  # semana y dificultad. Cada línea agrega una condición al WHERE.
  def games_for_points
    games = Leaderboard.counted_games(Game.all).joins(:player).merge(Player.visible)
    games = games.where(finished_at: Time.current.beginning_of_week..) if tab == "semana"
    games = games.joins(:cryptic).where(cryptics: { difficulty: difficulty }) if difficulty
    games
  end

  # UNA consulta agrupada por jugador: la base suma, cuenta y promedia, y
  # devuelve solo una fila por jugador (no se cargan las partidas en Ruby).
  # % sin pistas = promedio de un CASE que vale 100 si no usó pistas y 0 si usó.
  def points_rows
    stats = games_for_points
              .group("players.id", "players.name")
              .order(Arel.sql("SUM(games.points) DESC, AVG(games.elapsed_seconds) ASC, players.id ASC"))
              .pluck(Arel.sql("players.id"),
                     Arel.sql("players.name"),
                     Arel.sql("SUM(games.points)"),
                     Arel.sql("COUNT(games.id)"),
                     Arel.sql("AVG(games.elapsed_seconds)"),
                     Arel.sql("AVG(CASE WHEN games.hints_used = 0 THEN 100.0 ELSE 0 END)"))

    # La racha y la insignia se calculan en Ruby (dependen de la fecha de hoy).
    # Se traen todos los jugadores de la tabla en una sola consulta (sin N+1).
    player_ids = stats.map { |stat| stat[0] }
    players = Player.where(id: player_ids).index_by(&:id)

    stats.each_with_index.map do |stat, index|
      player_id, name, points, solved, avg_seconds, no_hint_pct = stat
      player = players[player_id]

      Row.new(position: index + 1, player_id: player_id, name: name, points: points, solved: solved,
              avg_seconds: avg_seconds.round, no_hint_pct: no_hint_pct.round,
              streak: player.effective_streak, best_streak: player.best_streak, badge: player.streak_badge)
    end
  end

  # Decisión (el enunciado dice "mejor racha (activa)"): primero la racha
  # activa y, en empate, la mejor racha histórica. La racha activa depende de
  # la fecha de hoy: la base la calcula con el mismo criterio que
  # Player#effective_streak (vale 0 si el último día resuelto es anterior a ayer).
  def streak_rows
    active_streak = Player.sanitize_sql_array(
      [ "CASE WHEN last_solved_on >= ? THEN current_streak ELSE 0 END", Date.current.yesterday ]
    )
    players = Player.visible.where("best_streak > 0")
                    .order(Arel.sql("#{active_streak} DESC"), best_streak: :desc, id: :asc)

    players.each_with_index.map do |player, index|
      Row.new(position: index + 1, player_id: player.id, name: player.name,
              streak: player.effective_streak, best_streak: player.best_streak, badge: player.streak_badge)
    end
  end
end
