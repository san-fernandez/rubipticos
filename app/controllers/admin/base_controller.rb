# frozen_string_literal: true

class Admin::BaseController < ApplicationController
  layout "admin"

  before_action :require_active_user
  before_action :require_admin!

  private

  def require_active_user
    return if Current.user.active?

    terminate_session
    redirect_to new_session_path, alert: "Tu usuario está desactivado."
  end

  def require_admin!
    return if Current.user.admin?

    redirect_to admin_root_path, alert: "No tenés permiso para entrar a esa sección."
  end
end
