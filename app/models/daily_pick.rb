# frozen_string_literal: true

# El Críptico del día de una fecha. Lo crea DailyCryptic la primera vez que
# se pide esa fecha; después no cambia.
class DailyPick < ApplicationRecord
  belongs_to :cryptic

  validates :date, presence: true, uniqueness: true
end
