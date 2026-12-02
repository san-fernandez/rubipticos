# frozen_string_literal: true

# Una partida: un jugador jugando un críptico. Cada críptico se juega una sola
# vez por jugador (índice único). El tiempo y los puntos los calcula el servidor.
class CreateGames < ActiveRecord::Migration[8.1]
  # Copia de los estados de Game: una migración no debe depender del modelo,
  # que puede cambiar después.
  STATUSES = %w[pending playing solved surrendered].freeze

  def change
    create_table :games do |t|
      t.references :player, null: false, foreign_key: true
      t.references :cryptic, null: false, foreign_key: true
      t.string :status, null: false, default: "pending"
      t.datetime :started_at
      t.datetime :finished_at
      t.integer :attempts_count, null: false, default: 0
      t.integer :hints_used, null: false, default: 0
      t.integer :elapsed_seconds
      t.integer :points, null: false, default: 0
      t.boolean :daily, null: false, default: false

      t.timestamps
    end

    add_index :games, %i[player_id cryptic_id], unique: true
    add_index :games, %i[player_id status]
    add_check_constraint :games, "status IN (#{quoted(STATUSES)})", name: "games_status_check"
    add_check_constraint :games, "attempts_count BETWEEN 0 AND 5", name: "games_attempts_count_check"
    add_check_constraint :games, "hints_used BETWEEN 0 AND 4", name: "games_hints_used_check"
    # Una partida que ya arrancó (en juego o terminada) siempre tiene hora de inicio.
    add_check_constraint :games, "status = 'pending' OR started_at IS NOT NULL", name: "games_started_at_check"
  end

  private

  def quoted(values) = values.map { |value| "'#{value}'" }.join(", ")
end
