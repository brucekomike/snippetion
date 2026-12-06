class SessionsController < ApplicationController
  def new
  end

  def create
    user = User.find_by(username: params[:username].to_s.strip.downcase)
    if user&.authenticate(params[:password].to_s)
      reset_session
      session[:user_id] = user.id
      redirect_to root_path, notice: "Signed in as #{user.username}."
    else
      flash.now[:alert] = "Invalid username or password."
      render :new, status: :unprocessable_entity
    end
  end

  def destroy
    reset_session
    redirect_to root_path, notice: "Signed out."
  end

  def casdoor
    unless CasdoorOidc.configured?
      redirect_to login_path, alert: "Casdoor OIDC is not configured."
      return
    end

    state = SecureRandom.hex(16)
    session[:oidc_state] = state
    redirect_to CasdoorOidc.authorize_url(redirect_uri: casdoor_callback_url, state: state), allow_other_host: true
  end

  def casdoor_callback
    expected_state = session.delete(:oidc_state)
    if expected_state.blank? || params[:state] != expected_state
      redirect_to login_path, alert: "Invalid OIDC state."
      return
    end

    info = CasdoorOidc.exchange_code(code: params[:code].to_s, redirect_uri: casdoor_callback_url)
    user = User.find_or_create_from_oidc(
      provider: "casdoor",
      uid: info[:uid],
      username: info[:username],
      email: info[:email],
      name: info[:name]
    )

    reset_session
    session[:user_id] = user.id
    redirect_to root_path, notice: "Signed in via Casdoor as #{user.username}."
  rescue CasdoorOidc::Error => e
    redirect_to login_path, alert: "Casdoor sign-in failed: #{e.message}"
  end
end
