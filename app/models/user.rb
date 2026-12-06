class User < ApplicationRecord
  USERNAME_FORMAT = /\A[a-z0-9_-]+\z/

  has_many :snippets, dependent: :nullify

  has_secure_password validations: false

  validates :username, presence: true, uniqueness: true, format: { with: USERNAME_FORMAT }
  validates :api_token, presence: true, uniqueness: true
  validates :password, length: { minimum: 6 }, if: -> { password.present? }
  validates :password, presence: true, on: :create, if: -> { oidc_uid.blank? }
  validates :password, confirmation: true, if: -> { password.present? }

  before_validation :normalize_username
  before_validation :ensure_api_token

  def self.find_or_create_from_oidc(provider:, uid:, username:, email: nil, name: nil)
    user = find_by(oidc_provider: provider, oidc_uid: uid.to_s)
    return user if user

    base = username.to_s.downcase.gsub(/[^a-z0-9_-]/, "-").gsub(/\A-+|-+\z/, "")
    base = "user" if base.empty?
    candidate = base
    suffix = 1
    while exists?(username: candidate)
      suffix += 1
      candidate = "#{base}-#{suffix}"
    end

    create!(
      username: candidate,
      email: email,
      name: name,
      oidc_provider: provider,
      oidc_uid: uid.to_s
    )
  end

  def regenerate_api_token!
    update!(api_token: SecureRandom.hex(24))
  end

  def setup_totp!
    self.totp_secret ||= ROTP::Base32.random
    self.totp_enabled = false
    save!
  end

  def enable_totp!(code)
    return false if totp_secret.blank?

    totp = ROTP::TOTP.new(totp_secret)
    matched_at = totp.verify(code.to_s.strip, drift_behind: 30)
    return false unless matched_at

    update!(totp_enabled: true, last_totp_at: matched_at)
    true
  end

  def disable_totp!
    update!(totp_secret: nil, totp_enabled: false, last_totp_at: nil)
  end

  def verify_one_time_totp!(code)
    return false unless totp_enabled? && totp_secret.present? && code.present?

    totp = ROTP::TOTP.new(totp_secret)
    matched_at = totp.verify(code.to_s.strip, drift_behind: 30, after: last_totp_at)
    return false unless matched_at

    update!(last_totp_at: matched_at)
    true
  end

  def totp_provisioning_uri
    return nil if totp_secret.blank?

    ROTP::TOTP.new(totp_secret, issuer: "Snippetion").provisioning_uri(username)
  end

  def totp_qr_svg
    uri = totp_provisioning_uri
    return nil unless uri

    RQRCode::QRCode.new(uri).as_svg(module_size: 4, standalone: true, use_path: true)
  end

  private

  def normalize_username
    self.username = username.to_s.strip.downcase
  end

  def ensure_api_token
    self.api_token = SecureRandom.hex(24) if api_token.blank?
  end
end
