# frozen_string_literal: true

# Página Mi racha: racha actual y mejor, insignia, puntos y el historial de
# partidas terminadas del jugador. Necesita un jugador (require_player).
class StreaksController < PublicController
  HISTORY_SIZE = 20

  before_action :require_player

  def show
    @player = current_player
    @solved_count = @player.games.solved.count
    # includes(:cryptic) trae los crípticos de todas las partidas en una sola
    # consulta, en lugar de una por fila (evita N+1).
    @games = @player.games.finished.includes(:cryptic).order(finished_at: :desc).limit(HISTORY_SIZE)
  end
end
