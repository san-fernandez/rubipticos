# frozen_string_literal: true

class DailyCryptic
  def self.for(date)
    ids = Cryptic.active.daily_candidates.order(:source_id).pluck(:id)
    return if ids.empty?

    Cryptic.find(ids[date.jd % ids.size])
  end
end
