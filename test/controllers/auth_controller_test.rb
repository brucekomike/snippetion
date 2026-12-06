require "test_helper"

class AuthControllerTest < ActionDispatch::IntegrationTest
  test "signs up, logs out, and logs in with username and password" do
    post "/signup", params: {
      user: { username: "alice", password: "password123", password_confirmation: "password123" }
    }
    assert_redirected_to root_path

    delete "/logout"
    assert_redirected_to root_path

    post "/login", params: { username: "alice", password: "wrong" }
    assert_response :unprocessable_entity

    post "/login", params: { username: "alice", password: "password123" }
    assert_redirected_to root_path
  end

  test "signs in via Casdoor OIDC callback" do
    with_casdoor_stub(uid: "cas-42", username: "casuser", email: "cas@example.com", name: "Cas User") do
      get "/auth/casdoor"
      assert_response :redirect
      state = URI.decode_www_form(URI.parse(response.location).query).to_h["state"]

      get "/auth/casdoor/callback", params: { code: "auth-code", state: state }
      assert_redirected_to root_path
      assert User.find_by!(oidc_provider: "casdoor", oidc_uid: "cas-42", username: "casuser")
    end
  end

  test "manages api token and TOTP in settings" do
    user = User.create!(username: "alice", password: "password123", password_confirmation: "password123")
    post "/login", params: { username: "alice", password: "password123" }

    get "/settings"
    assert_response :success
    assert_includes response.body, user.api_token

    old_token = user.api_token
    post "/settings/rotate_token"
    assert_redirected_to settings_path
    assert_not_equal old_token, user.reload.api_token

    post "/settings/setup_totp"
    assert_redirected_to settings_path
    code = ROTP::TOTP.new(user.reload.totp_secret).now
    post "/settings/enable_totp", params: { code: code }
    assert_redirected_to settings_path
    assert user.reload.totp_enabled?
  end

  private

  def with_casdoor_stub(claims)
    singleton = CasdoorOidc.singleton_class
    orig_configured = CasdoorOidc.method(:configured?)
    orig_endpoint = CasdoorOidc.method(:endpoint)
    orig_client_id = CasdoorOidc.method(:client_id)
    orig_exchange = CasdoorOidc.method(:exchange_code)

    singleton.define_method(:configured?) { true }
    singleton.define_method(:endpoint) { "https://casdoor.example.com" }
    singleton.define_method(:client_id) { "cid" }
    singleton.define_method(:exchange_code) { |code:, redirect_uri:| claims }
    yield
  ensure
    singleton.define_method(:configured?, orig_configured)
    singleton.define_method(:endpoint, orig_endpoint)
    singleton.define_method(:client_id, orig_client_id)
    singleton.define_method(:exchange_code, orig_exchange)
  end
end
