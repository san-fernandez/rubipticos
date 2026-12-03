# frozen_string_literal: true

# date.jd sube de a uno por día: misma fecha, misma posición en la lista.
class DailyCryptic
  def self.for(date)
    ids = Cryptic.active.daily_candidates.order(:source_id).pluck(:id)
    return if ids.empty?

    Cryptic.find(ids[date.jd % ids.size])
  end
end
