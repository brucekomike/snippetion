module Authentication
  extend ActiveSupport::Concern

  included do
    helper_method :current_user
  end

  private

  def current_user
    return @current_user if defined?(@current_user)

    @current_user = if session[:user_id].present?
      User.find_by(id: session[:user_id])
    elsif provided_token.present?
      User.find_by(api_token: provided_token)
    end
  end

  def legacy_access_token_valid?
    expected = ENV["ACCESS_TOKEN"].to_s
    return false if expected.blank?

    provided = provided_token
    provided.present? && ActiveSupport::SecurityUtils.secure_compare(provided, expected)
  end

  def provided_token
    params[:token].presence || bearer_token
  end

  def bearer_token
    header = request.authorization.to_s
    match = /\ABearer\s+(.+)\z/.match(header)
    match && match[1]
  end

  def require_login!
    return if current_user || legacy_access_token_valid?

    respond_to do |format|
      format.html { redirect_to login_path, alert: "Please sign in to continue." }
      format.any do
        response.set_header("WWW-Authenticate", 'Bearer realm="snippetion"')
        render plain: "unauthorized\n", status: :unauthorized
      end
    end
  end

  def current_token_query
    params[:token].present? ? "?token=#{CGI.escape(params[:token])}" : ""
  end
end
