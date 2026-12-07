# frozen_string_literal: true

# Qué críptico fue el del día en cada fecha. Se completa la primera vez que
# alguien pide el del día; desde ahí queda fijo aunque el admin cambie los
# reservados, y permite no repetir un críptico hasta haber usado todos.
class CreateDailyPicks < ActiveRecord::Migration[8.1]
  def change
    create_table :daily_picks do |t|
      t.date :date, null: false
      t.references :cryptic, null: false, foreign_key: true
      t.timestamps
    end
    add_index :daily_picks, :date, unique: true
  end
end
