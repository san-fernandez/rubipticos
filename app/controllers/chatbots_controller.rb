# frozen_string_literal: true

class ChatbotsController < PublicController
  def show
    @node = ChatbotTree.node(params[:node].presence || session[:chatbot_node])
    session[:chatbot_node] = @node.id
  end
end
