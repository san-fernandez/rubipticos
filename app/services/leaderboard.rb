# frozen_string_literal: true

# Tabla de posiciones. Devuelve solo UNA página de filas (TOP por página); la
# consulta usa LIMIT/OFFSET, así que no se cargan jugadores que no se muestran.
# La primera página es el top 20 de la consigna. La posición del jugador actual
# (si no está en la página) se pide aparte con row_for.
#
#   Leaderboard.call(tab: "semana", difficulty: "medio", page: 2) # => [Row, Row, ...]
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
  TOP = 20 # filas por página: la página 1 es el top 20

  # Orden de las pestañas de puntos: más puntos, luego menor tiempo promedio,
  # y por último el id para que el orden sea siempre el mismo.
  POINTS_ORDER = "SUM(games.points) DESC, AVG(games.elapsed_seconds) ASC, players.id ASC"

  # Columnas que se piden por jugador en las pestañas de puntos. El orden importa:
  # build_points_row las lee por posición (0 = id, 1 = nombre, 2 = puntos, etc.).
  # % sin pistas = promedio de un CASE que vale 100 si no usó pistas y 0 si usó.
  POINTS_COLUMNS = [
    Arel.sql("players.id"),
    Arel.sql("players.name"),
    Arel.sql("SUM(games.points)"),
    Arel.sql("COUNT(games.id)"),
    Arel.sql("AVG(games.elapsed_seconds)"),
    Arel.sql("AVG(CASE WHEN games.hints_used = 0 THEN 100.0 ELSE 0 END)")
  ].freeze

  # Una fila de la tabla. Struct arma una clase chica que solo guarda estos datos.
  Row = Struct.new(:position, :player_id, :name, :points, :solved, :avg_seconds, :no_hint_pct,
                   :streak, :best_streak, :badge, keyword_init: true)

  attr_reader :tab, :difficulty

  def self.call(tab:, difficulty: nil, page: 1)
    new(tab: tab, difficulty: difficulty, page: page).rows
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
  # La página puede llegar como texto, nil o cualquier cosa: se pasa a texto y
  # después a número para que nunca falle (lo inválido queda en 0 y se corrige
  # en current_page).
  def initialize(tab:, difficulty: nil, page: 1)
    @tab = TABS.include?(tab) ? tab : DEFAULT_TAB
    @difficulty = Cryptic::DIFFICULTIES.include?(difficulty) ? difficulty : nil
    @requested_page = page.to_s.to_i
  end

  def points_tab?
    tab != "rachas"
  end

  # Cuántos jugadores tiene la tabla en total (todas las páginas).
  def total_count
    @total_count ||= count_players
  end

  def total_pages
    (total_count / TOP.to_f).ceil
  end

  # Página que realmente se muestra: nunca menor a 1 ni mayor a la última.
  def current_page
    page = @requested_page
    page = 1 if page < 1
    last_page = [ total_pages, 1 ].max
    page = last_page if page > last_page
    page
  end

  # Las filas de la página actual (un Array común de Row).
  def rows
    @rows ||= build_rows
  end

  # Las mismas filas, envueltas para que Kaminari dibuje los links de página.
  # La consulta ya trajo solo esta página, por eso se le pasan total_count,
  # limit y offset (Kaminari no vuelve a cortar nada).
  def paginated_rows
    Kaminari.paginate_array(rows, total_count: total_count, limit: TOP, offset: offset)
  end

  # La fila de un jugador con su posición REAL en toda la tabla, aunque no esté
  # en la página actual. Devuelve nil si no aparece en la tabla (bloqueado,
  # sin partidas resueltas, sin racha, etc.).
  def row_for(player)
    return nil if player.nil?

    if tab == "rachas"
      streak_row_for(player)
    else
      points_row_for(player)
    end
  end

  private

  # Cuántas filas se saltea la consulta para llegar a la página actual.
  def offset
    (current_page - 1) * TOP
  end

  def count_players
    if tab == "rachas"
      streak_players.count
    else
      games_for_points.distinct.count("games.player_id")
    end
  end

  def build_rows
    if tab == "rachas"
      streak_rows
    else
      points_rows
    end
  end

  # Filtros encadenados sobre las mismas partidas: reinicio, bloqueados,
  # semana y dificultad. Cada línea agrega una condición al WHERE.
  def games_for_points
    games = Leaderboard.counted_games(Game.all).joins(:player).merge(Player.visible)
    games = games.where(finished_at: Time.current.beginning_of_week..) if tab == "semana"
    games = games.joins(:cryptic).where(cryptics: { difficulty: difficulty }) if difficulty
    games
  end

  # UNA consulta agrupada por jugador que trae solo TOP filas (LIMIT/OFFSET):
  # la base suma, cuenta y promedia, y devuelve una fila por jugador (no se
  # cargan las partidas en Ruby).
  def points_rows
    stats = games_for_points
              .group("players.id", "players.name")
              .order(Arel.sql(POINTS_ORDER))
              .limit(TOP)
              .offset(offset)
              .pluck(*POINTS_COLUMNS)

    # La racha y la insignia se calculan en Ruby (dependen de la fecha de hoy).
    # Se traen solo los jugadores de esta página en una consulta (sin N+1).
    player_ids = stats.map { |stat| stat[0] }
    players = Player.where(id: player_ids).index_by(&:id)

    rows = []
    stats.each_with_index do |stat, index|
      player = players[stat[0]]
      rows << build_points_row(offset + index + 1, stat, player)
    end
    rows
  end

  # Arma una Row de puntos a partir de una fila de POINTS_COLUMNS y su Player.
  def build_points_row(position, stat, player)
    player_id, name, points, solved, avg_seconds, no_hint_pct = stat

    Row.new(position: position, player_id: player_id, name: name, points: points, solved: solved,
            avg_seconds: avg_seconds.round, no_hint_pct: no_hint_pct.round,
            streak: player.effective_streak, best_streak: player.best_streak, badge: player.streak_badge)
  end

  # Fila de un jugador en las pestañas de puntos. La posición es la cantidad de
  # jugadores que están mejor que él más uno (se cuenta en la base, no en Ruby).
  def points_row_for(player)
    stat = games_for_points
             .where(player_id: player.id)
             .group("players.id", "players.name")
             .pluck(*POINTS_COLUMNS)
             .first
    return nil if stat.nil?

    position = points_better_than(stat) + 1
    build_points_row(position, stat, player)
  end

  # Cuántos jugadores tienen más puntos, o los mismos puntos y menor tiempo
  # promedio, o todo igual y menor id (el mismo criterio que POINTS_ORDER).
  def points_better_than(stat)
    player_id = stat[0]
    points = stat[2]
    avg_seconds = stat[4]

    better = games_for_points
               .group("players.id")
               .having("SUM(games.points) > :points " \
                       "OR (SUM(games.points) = :points AND AVG(games.elapsed_seconds) < :avg) " \
                       "OR (SUM(games.points) = :points AND AVG(games.elapsed_seconds) = :avg AND players.id < :id)",
                       points: points, avg: avg_seconds, id: player_id)
    # count con group devuelve un hash con una entrada por jugador.
    better.count.size
  end

  # Jugadores de la pestaña Mejores rachas: visibles y con alguna racha.
  def streak_players
    Player.visible.where("best_streak > 0")
  end

  # Decisión (el enunciado dice "mejor racha (activa)"): primero la racha
  # activa y, en empate, la mejor racha histórica. La racha activa depende de
  # la fecha de hoy: la base la calcula con el mismo criterio que
  # Player#effective_streak (vale 0 si el último día resuelto es anterior a ayer).
  def active_streak_sql
    Player.sanitize_sql_array(
      [ "CASE WHEN last_solved_on >= ? THEN current_streak ELSE 0 END", Date.current.yesterday ]
    )
  end

  # Solo se cargan los TOP jugadores de la página (LIMIT/OFFSET).
  def streak_rows
    players = streak_players
                .order(Arel.sql("#{active_streak_sql} DESC"), best_streak: :desc, id: :asc)
                .limit(TOP)
                .offset(offset)

    rows = []
    players.each_with_index do |player, index|
      rows << build_streak_row(offset + index + 1, player)
    end
    rows
  end

  def build_streak_row(position, player)
    Row.new(position: position, player_id: player.id, name: player.name,
            streak: player.effective_streak, best_streak: player.best_streak, badge: player.streak_badge)
  end

  # Fila de un jugador en Mejores rachas. Misma idea que points_row_for:
  # posición = jugadores mejores que él + 1, contados en la base.
  def streak_row_for(player)
    return nil if player.blocked? || player.best_streak <= 0

    # La racha activa (CASE) se repite en cada condición y la fecha entra como
    # parámetro con nombre (:yesterday), sin interpolar texto en el SQL.
    better = streak_players.where(
      "CASE WHEN last_solved_on >= :yesterday THEN current_streak ELSE 0 END > :active " \
      "OR (CASE WHEN last_solved_on >= :yesterday THEN current_streak ELSE 0 END = :active AND best_streak > :best) " \
      "OR (CASE WHEN last_solved_on >= :yesterday THEN current_streak ELSE 0 END = :active " \
      "AND best_streak = :best AND id < :id)",
      yesterday: Date.current.yesterday, active: player.effective_streak, best: player.best_streak, id: player.id
    )
    build_streak_row(better.count + 1, player)
  end
end
