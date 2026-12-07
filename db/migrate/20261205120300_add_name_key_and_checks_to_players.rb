# frozen_string_literal: true

# La unicidad del nombre sin distinguir mayúsculas usaba lower(name), pero el
# lower() de SQLite solo pasa a minúscula las letras ASCII: «Ñandú» y «ñandú»
# eran nombres distintos. name_key guarda el nombre en minúscula calculado en
# Ruby (que sí entiende tildes y Ñ) y lleva el índice único.
class AddNameKeyAndChecksToPlayers < ActiveRecord::Migration[8.1]
  class MigrationPlayer < ActiveRecord::Base
    self.table_name = "players"
  end

  def up
    add_column :players, :name_key, :string

    MigrationPlayer.reset_column_information
    MigrationPlayer.find_each do |player|
      player.update_columns(name_key: player.name.unicode_normalize(:nfkc).downcase)
    end

    change_column_null :players, :name_key, false
    remove_index :players, name: "index_players_on_lower_name"
    add_index :players, :name_key, unique: true

    add_check_constraint :players, "length(name) BETWEEN 3 AND 20", name: "players_name_length_check"
    add_check_constraint :players, "current_streak >= 0 AND best_streak >= 0", name: "players_streaks_check"
  end

  def down
    remove_check_constraint :players, name: "players_streaks_check"
    remove_check_constraint :players, name: "players_name_length_check"
    remove_index :players, :name_key
    add_index :players, "lower(name)", unique: true, name: "index_players_on_lower_name"
    remove_column :players, :name_key
  end
end
