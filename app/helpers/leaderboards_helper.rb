# frozen_string_literal: true

# Lógica de presentación de la tabla de posiciones (las vistas solo imprimen).
module LeaderboardsHelper
  TAB_LABELS = { "semana" => "Esta semana", "historico" => "Histórico", "rachas" => "Mejores rachas" }.freeze

  def leaderboard_tab_label(tab)
    TAB_LABELS.fetch(tab)
  end

  # Resalta la fila del jugador actual (clase de Bootstrap).
  def leaderboard_row_class(row)
    "table-warning fw-semibold" if current_player && row.player_id == current_player.id
  end

  # Clase de un botón del filtro: lleno si es el elegido, con borde si no.
  def leaderboard_filter_class(selected)
    selected ? "btn btn-sm btn-primary" : "btn btn-sm btn-outline-primary"
  end
end
