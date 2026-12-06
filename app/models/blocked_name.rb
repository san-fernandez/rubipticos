# frozen_string_literal: true

class BlockedName < ApplicationRecord
  normalizes :term, with: ->(term) { term.strip.downcase }

  # Unicidad también en la base (índice único en term).
  validates :term, presence: true, uniqueness: true

  def self.matches?(name)
    return false if name.blank?

    downcased = name.downcase
    pluck(:term).any? { |term| downcased.include?(term) }
  end
end
