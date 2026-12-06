class SettingsController < ApplicationController
  before_action :require_login!

  def show
  end

  def rotate_token
    current_user.regenerate_api_token!
    redirect_to settings_path, notice: "API token regenerated."
  end

  def setup_totp
    current_user.setup_totp!
    redirect_to settings_path, notice: "Scan the QR code and verify with a 6-digit code."
  end

  def enable_totp
    if current_user.enable_totp!(params[:code])
      redirect_to settings_path, notice: "TOTP enabled."
    else
      redirect_to settings_path, alert: "Invalid TOTP code."
    end
  end

  def disable_totp
    current_user.disable_totp!
    redirect_to settings_path, notice: "TOTP disabled."
  end
end
