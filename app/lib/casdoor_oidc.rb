require "json"
require "net/http"
require "uri"

class CasdoorOidc
  class Error < StandardError; end

  def self.configured?
    endpoint.present? && client_id.present? && client_secret.present?
  end

  def self.endpoint
    ENV["CASDOOR_ENDPOINT"].to_s.sub(%r{/\z}, "")
  end

  def self.client_id
    ENV["CASDOOR_CLIENT_ID"].to_s
  end

  def self.client_secret
    ENV["CASDOOR_CLIENT_SECRET"].to_s
  end

  def self.authorize_url(redirect_uri:, state:)
    query = URI.encode_www_form(
      client_id: client_id,
      response_type: "code",
      redirect_uri: redirect_uri,
      scope: "openid profile email",
      state: state
    )
    "#{endpoint}/login/oauth/authorize?#{query}"
  end

  def self.exchange_code(code:, redirect_uri:)
    token_uri = URI.parse("#{endpoint}/api/login/oauth/access_token")
    res = Net::HTTP.post_form(token_uri, {
      grant_type: "authorization_code",
      client_id: client_id,
      client_secret: client_secret,
      code: code,
      redirect_uri: redirect_uri
    })
    raise Error, "Casdoor token exchange failed (#{res.code})" unless res.is_a?(Net::HTTPSuccess)

    token_data = JSON.parse(res.body)
    access_token = token_data["access_token"]
    raise Error, "Missing access_token from Casdoor" if access_token.blank?

    userinfo_uri = URI.parse("#{endpoint}/api/userinfo")
    req = Net::HTTP::Get.new(userinfo_uri)
    req["Authorization"] = "Bearer #{access_token}"
    info_res = Net::HTTP.start(userinfo_uri.host, userinfo_uri.port, use_ssl: userinfo_uri.scheme == "https") do |http|
      http.request(req)
    end
    raise Error, "Casdoor userinfo failed (#{info_res.code})" unless info_res.is_a?(Net::HTTPSuccess)

    info = JSON.parse(info_res.body)
    uid = info["sub"] || info["id"] || info["name"]
    raise Error, "Missing subject in Casdoor userinfo" if uid.blank?

    {
      uid: uid.to_s,
      username: info["preferred_username"] || info["name"] || info["email"]&.split("@")&.first || uid.to_s,
      email: info["email"],
      name: info["displayName"] || info["name"]
    }
  end
end
