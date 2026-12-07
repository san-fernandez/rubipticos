# frozen_string_literal: true

class BlockedName < ApplicationRecord
  normalizes :term, with: ->(term) { term.strip.downcase }

  # Unicidad también en la base (índice único en term).
  # Con menos de 3 letras bloquearía casi cualquier nombre ("a" rechaza "Óscar").
  validates :term, presence: true, uniqueness: true, length: { minimum: Player::NAME_LENGTH.min, allow_blank: true }

  def self.matches?(name)
    return false if name.blank?

    downcased = name.downcase
    pluck(:term).any? { |term| downcased.include?(term) }
  end
end
