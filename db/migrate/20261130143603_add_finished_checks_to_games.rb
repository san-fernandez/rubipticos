# frozen_string_literal: true

# Una partida terminada (resuelta o rendida) siempre tiene hora de fin y tiempo.
# Va en una migración nueva porque create_games ya está publicada en GitHub.
class AddFinishedChecksToGames < ActiveRecord::Migration[8.1]
  NOT_FINISHED = "status NOT IN ('solved', 'surrendered')"

  def change
    add_check_constraint :games, "#{NOT_FINISHED} OR finished_at IS NOT NULL",
                         name: "games_finished_at_check"
    add_check_constraint :games, "#{NOT_FINISHED} OR elapsed_seconds IS NOT NULL",
                         name: "games_elapsed_seconds_check"
  end
end
