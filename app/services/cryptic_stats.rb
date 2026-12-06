# frozen_string_literal: true

# Estadísticas de cada críptico para el admin: veces jugado, porcentaje
# resuelto y tiempo promedio. Las usa Admin::CrypticsController
# (app/controllers/admin/cryptics_controller.rb), en el listado y el detalle.
#
#   CrypticStats.call(cryptic)          # => { plays: 4, solved_pct: 75, avg_seconds: 132 }
#   CrypticStats.for_all([ 1, 2, 3 ])   # => { 1 => {...}, 3 => {...} }
#
# Decisiones:
# - "Veces jugado" cuenta las partidas terminadas (resueltas o rendidas). Las
#   que siguen abiertas no tienen resultado todavía, así que no cuentan.
# - "Tiempo promedio" es solo de las resueltas.
class CrypticStats
  EMPTY = { plays: 0, solved_pct: nil, avg_seconds: nil }.freeze

  def self.call(cryptic)
    for_all([ cryptic.id ]).fetch(cryptic.id, EMPTY)
  end

  # Todas las estadísticas de un listado en UNA sola consulta (sin N+1): la
  # base agrupa las partidas por críptico y calcula cada número con SQL.
  # Los crípticos que nadie jugó no aparecen en el resultado.
  def self.for_all(cryptic_ids)
    rows = Game.finished
               .where(cryptic_id: cryptic_ids)
               .group(:cryptic_id)
               .pluck(:cryptic_id,
                      Arel.sql("COUNT(*)"),
                      Arel.sql("AVG(CASE WHEN status = 'solved' THEN 100.0 ELSE 0 END)"),
                      Arel.sql("AVG(CASE WHEN status = 'solved' THEN elapsed_seconds END)"))

    stats = {}
    rows.each do |cryptic_id, plays, solved_pct, avg_seconds|
      stats[cryptic_id] = { plays: plays, solved_pct: solved_pct.round, avg_seconds: round_or_nil(avg_seconds) }
    end
    stats
  end

  # Si ninguna partida se resolvió, el promedio de tiempo es NULL (nil en Ruby).
  def self.round_or_nil(value)
    if value.nil?
      nil
    else
      value.round
    end
  end
  private_class_method :round_or_nil
end
