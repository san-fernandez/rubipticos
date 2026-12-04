# frozen_string_literal: true

class CrypticPicker
  def self.call(player:, difficulty:)
    Cryptic.active
           .regular
           .where(difficulty:)
           .where.not(id: player.games.select(:cryptic_id))
           .order(Arel.sql("RANDOM()"))
           .first
  end
end
