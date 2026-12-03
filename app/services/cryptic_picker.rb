# frozen_string_literal: true

# Los reservados para el Críptico del día no salen en partidas comunes.
class CrypticPicker
  def self.call(player:, difficulty:)
    Cryptic.active
           .regular
           .where(difficulty:)
           .where.not(id: player.games.select(:cryptic_id)) # subconsulta SQL, no trae ids a Ruby
           .order(Arel.sql("RANDOM()"))
           .first
  end
end
