require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "authenticates with password and generates unique api_token" do
    user = User.create!(username: "alice", password: "secret123", password_confirmation: "secret123")
    assert user.authenticate("secret123")
    assert_not user.authenticate("wrong")
    assert user.api_token.present?

    old_token = user.api_token
    user.regenerate_api_token!
    assert_not_equal old_token, user.api_token
  end

  test "enforces one-time TOTP verification and blocks replay" do
    user = User.create!(username: "bob", password: "secret123", password_confirmation: "secret123")
    user.setup_totp!
    code = ROTP::TOTP.new(user.totp_secret).now
    assert user.enable_totp!(code)
    assert user.totp_enabled?

    travel_to 35.seconds.from_now do
      next_code = ROTP::TOTP.new(user.totp_secret).now
      assert user.verify_one_time_totp!(next_code)
      assert_not user.verify_one_time_totp!(next_code)
    end
  end

  test "creates and finds users from OIDC claims" do
    u1 = User.find_or_create_from_oidc(provider: "casdoor", uid: "u-1", username: "Alice.Dev", email: "a@example.com")
    assert_equal "alice-dev", u1.username

    u2 = User.find_or_create_from_oidc(provider: "casdoor", uid: "u-1", username: "Alice.Dev")
    assert_equal u1.id, u2.id
  end
end
