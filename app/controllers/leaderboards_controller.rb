# frozen_string_literal: true

# Tabla de posiciones. Es pública: no exige jugador (current_player puede ser nil).
# Controlador fino: la consulta y el orden están en el servicio Leaderboard.
class LeaderboardsController < PublicController
  def show
    @leaderboard = Leaderboard.new(tab: params[:tab], difficulty: params[:difficulty].presence)
    rows = @leaderboard.rows

    @top_rows = rows.first(Leaderboard::TOP)
    @my_row = find_my_row(rows)
  end

  private

  # Fila del jugador actual, para mostrarla al pie si no está en el top 20.
  def find_my_row(rows)
    return nil if current_player.nil?

    rows.find { |row| row.player_id == current_player.id }
  end
end
