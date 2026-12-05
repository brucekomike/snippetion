module TokenAuthenticatable
  extend ActiveSupport::Concern

  included do
    before_action :authenticate_with_token!
  end

  private

  def authenticate_with_token!
    expected = configured_access_token
    return if expected.blank?

    provided = provided_token
    return if provided.present? && ActiveSupport::SecurityUtils.secure_compare(provided, expected)

    response.set_header("WWW-Authenticate", 'Bearer realm="snippetion"')
    render plain: "unauthorized\n", status: :unauthorized
  end

  def configured_access_token
    ENV["ACCESS_TOKEN"].to_s
  end

  def provided_token
    params[:token].presence || bearer_token
  end

  def bearer_token
    header = request.authorization.to_s
    match = /\ABearer\s+(.+)\z/.match(header)
    match && match[1]
  end

  def current_token_query
    params[:token].present? ? "?token=#{CGI.escape(params[:token])}" : ""
  end
end
