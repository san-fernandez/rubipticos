# frozen_string_literal: true

# El Críptico del día: igual para todos y fijo durante todo el día.
#
#   DailyCryptic.for(Date.current) # => Cryptic (o nil si no hay reservados)
#
# La primera vez que se pide una fecha se elige entre los crípticos que el
# admin reservó (daily_candidate) y la elección se guarda en daily_picks.
# Desde ahí no cambia aunque el admin reserve o libere otros durante el día.
#
# Cómo se elige: primero entre los reservados que nunca fueron del día, en
# forma determinística a partir de la fecha. Si ya se usaron todos, vuelve el
# que hace más tiempo que no sale (el admin debería reservar más).
class DailyCryptic
  def self.for(date)
    DailyPick.find_by(date:)&.cryptic || pick!(date)
  end

  def self.pick!(date)
    cryptic = choose(date)
    return unless cryptic

    DailyPick.create!(date:, cryptic:).cryptic
  rescue ActiveRecord::RecordNotUnique
    # Otro pedido eligió el de esta fecha al mismo tiempo: vale el suyo.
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
