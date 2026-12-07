# frozen_string_literal: true

class Admin::SettingsController < Admin::BaseController
  before_action :set_setting

  def edit
  end

  def update
    if @setting.update(params.expect(setting: %i[source_url welcome_text]))
      redirect_to edit_admin_setting_path, notice: "Configuración guardada."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private

  def set_setting
    @setting = Setting.current
  end
end
