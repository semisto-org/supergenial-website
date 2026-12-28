class User < ApplicationRecord
  include Choices

  OTP_ISSUER = "Admin Super Génial"

  has_secure_password
  has_many :sessions, dependent: :destroy
  has_many :oauth_tokens, class_name: "Oauth::Token", dependent: :delete_all
  has_many :oauth_authorization_codes, class_name: "Oauth::AuthorizationCode", dependent: :delete_all

  has_many :tagged_invoices, class_name: "Invoice", foreign_key: :collaborator_id, dependent: :restrict_with_error, inverse_of: :collaborator
  has_many :tagged_purchase_invoices, class_name: "PurchaseInvoice", foreign_key: :collaborator_id, dependent: :restrict_with_error, inverse_of: :collaborator

  # admin: full access. accountant: reads everything, comments, and closes VAT periods.
  # collaborator: only sees their own dashboard (CollaboratorAccount).
  choices :role, admin: "Administrateur", accountant: "Comptable", collaborator: "Collaborateur"

  encrypts :otp_secret

  normalizes :email_address, with: ->(e) { e.strip.downcase }

  validates :email_address, presence: true, uniqueness: true

  def can_write? = admin?

  def display_name = name.presence || email_address

  def to_s = display_name

  def two_factor_enabled? = otp_enabled_at.present? && otp_secret.present?

  # Accepts each code once (replays are refused) with 30 seconds of clock drift.
  def verify_otp(code, secret: otp_secret)
    return false if secret.blank? || code.blank?
    timestamp = ROTP::TOTP.new(secret, issuer: OTP_ISSUER).verify(code.to_s.gsub(/\s/, ""), drift_behind: 30, after: otp_last_used_at)
    timestamp.present? && update_columns(otp_last_used_at: timestamp)
  end

  def enable_two_factor!(secret, code)
    return false unless verify_otp(code, secret:)
    update!(otp_secret: secret, otp_enabled_at: Time.current)
  end

  def reset_two_factor!
    update!(otp_secret: nil, otp_enabled_at: nil, otp_last_used_at: nil)
    sessions.destroy_all
  end

  def provisioning_uri(secret) = ROTP::TOTP.new(secret, issuer: OTP_ISSUER).provisioning_uri(email_address)
end
