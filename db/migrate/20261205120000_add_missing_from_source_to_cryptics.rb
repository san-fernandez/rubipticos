# frozen_string_literal: true

# Distingue los crípticos que desactivó el sincronizador (porque ya no venían en
# la fuente) de los que desactivó el admin a mano. Solo los primeros se
# reactivan solos si vuelven a aparecer en la fuente.
class AddMissingFromSourceToCryptics < ActiveRecord::Migration[8.1]
  def change
    add_column :cryptics, :missing_from_source, :boolean, default: false, null: false
  end
end
