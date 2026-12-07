# frozen_string_literal: true

# Elige el Críptico del día y lo guarda en daily_picks: queda fijo todo el día.
# Primero usa los reservados que nunca salieron, después, el que hace más tiempo que no salió.
class DailyCryptic
  def self.for(date)
    DailyPick.find_by(date:)&.cryptic || pick!(date)
  end

  def self.pick!(date)
    cryptic = choose(date)
    return unless cryptic

    DailyPick.create!(date:, cryptic:).cryptic
  rescue ActiveRecord::RecordNotUnique
    # Otro pedido lo eligió al mismo tiempo: se usa ese.
    DailyPick.find_by!(date:).cryptic
  end

  def self.choose(date)
    candidates = Cryptic.active.daily_candidates
    unused_ids = candidates.where.not(id: DailyPick.select(:cryptic_id)).order(:source_id).pluck(:id)
    return Cryptic.find(unused_ids[date.jd % unused_ids.size]) if unused_ids.any?

    candidates.left_joins(:daily_picks).group(:id).order(Arel.sql("MAX(daily_picks.date)"), :source_id).first
  end
  private_class_method :pick!, :choose
end
