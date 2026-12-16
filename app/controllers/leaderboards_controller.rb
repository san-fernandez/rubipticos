# frozen_string_literal: true

# Tabla de posiciones. Es pública: no exige jugador (current_player puede ser nil).
# Controlador fino: la consulta, el orden y la paginación están en el servicio Leaderboard.
class LeaderboardsController < PublicController
  def show
    @leaderboard = Leaderboard.new(tab: params[:tab], difficulty: params[:difficulty].presence, page: params[:page])
    @rows = @leaderboard.paginated_rows
    @my_row = find_my_row(@rows)
  end

  private

  # Fila del jugador actual para mostrarla al pie, con su posición real.
  # Devuelve nil si no hay jugador, si ya está en la página que se ve
  # (ahí se resalta) o si no aparece en la tabla.
  def find_my_row(rows)
    return nil if current_player.nil?

    already_listed = rows.any? { |row| row.player_id == current_player.id }
    return nil if already_listed

    @leaderboard.row_for(current_player)
  end
end
