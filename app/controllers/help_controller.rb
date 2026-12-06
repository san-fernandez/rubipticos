# frozen_string_literal: true

class HelpController < PublicController
  SECTIONS = %w[what_is parts attempts hints scoring streaks daily].freeze

  def show
    @sections = SECTIONS.map { |id| ChatbotTree.node(id) }
    @type_nodes = ChatbotTree.type_nodes
  end
end
