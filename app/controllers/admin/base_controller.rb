# frozen_string_literal: true

class Admin::BaseController < ApplicationController
  layout "admin"

  before_action :require_active_user
  before_action :require_admin!

  MAX_PAGE = 100_000

  private

  # Número de página para kaminari. Un valor enorme o raro rompía la consulta
  # (offset fuera de rango en SQLite): se acota a un entero razonable.
  def page_number
    params[:page].to_s[/\A\d+\z/].to_i.clamp(1, MAX_PAGE)
  end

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
