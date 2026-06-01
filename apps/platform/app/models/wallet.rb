# == Schema Information
#
# Table name: wallets
# Database name: primary
#
#  id                    :bigint           not null, primary key
#  address               :string           not null
#  admin                 :boolean          default(FALSE), not null
#  first_connected_at    :datetime
#  last_connect_at       :datetime
#  last_ip               :string
#  locked_to_referral_at :datetime
#  message               :string
#  message_generated_at  :datetime
#  referral_code         :string           not null
#  created_at            :datetime         not null
#  updated_at            :datetime         not null
#  locked_to_referral_id :bigint
#
# Indexes
#
#  index_wallets_on_address                (address) UNIQUE
#  index_wallets_on_locked_to_referral_id  (locked_to_referral_id)
#  index_wallets_on_referral_code          (referral_code) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (locked_to_referral_id => referrals.id)
#

# frozen_string_literal: true

class Wallet < ApplicationRecord
  include Notable

  has_many :referrals, dependent: :destroy
  has_many :referred_wallets, class_name: "Referral", foreign_key: :referred_by_wallet_id, dependent: :nullify,
                              inverse_of: :referred_by_wallet
  has_many :referral_rewards, foreign_key: :referrer_wallet_id, dependent: :destroy
  belongs_to :locked_to_referral, class_name: "Referral", optional: true

  validates :address, presence: true, uniqueness: { case_sensitive: false }
  validates :referral_code, presence: true, uniqueness: { case_sensitive: false }
  validate :valid_ethereum_address?

  before_validation :normalize_address
  before_validation :generate_referral_code, on: :create

  ETHEREUM_ADDRESS_REGEX = /\A0x[a-fA-F0-9]{40}\z/

  # Nonce TTL: 5 minutes for security
  NONCE_TTL = 5.minutes

  # NOTE: Message signing auth is not currently used (replaced by Google OAuth),
  # but kept here for potential future use (e.g. on-chain proof of ownership).

  # Generate an EIP-4361 (Sign-In with Ethereum) compliant authentication message
  # Uses cryptographically secure random nonce with expiration tracking
  def generate_auth_message!
    nonce = SecureRandom.uuid
    issued_at = Time.current
    expiration_time = issued_at + NONCE_TTL
    domain = URI.parse(Rails.application.config.site[:url]).host

    message = <<~MESSAGE.strip
      #{domain} wants you to sign in with your Ethereum account:
      #{address}

      Sign in to Ern Admin

      URI: #{Rails.application.config.site[:url]}
      Version: 1
      Chain ID: 1
      Nonce: #{nonce}
      Issued At: #{issued_at.iso8601}
      Expiration Time: #{expiration_time.iso8601}
    MESSAGE

    update!(message:, message_generated_at: issued_at)
    message
  end

  def verify_signature(signature)
    return false if message.blank?
    return false if signature.blank?

    if nonce_expired?
      Rails.logger.warn "Authentication nonce expired for wallet #{id}"
      return false
    end

    begin
      signature = signature.strip

      public_key = Eth::Key.personal_recover(message, signature)
      return false if public_key.nil?
      recovered_address = Eth::Utils.public_key_to_address(public_key).downcase
      return false if address.downcase != recovered_address

      true
    rescue StandardError => e
      Rails.logger.error "Signature verification failed: #{e.message}"
      Rails.logger.error "Message: #{message.inspect}"
      Rails.logger.error "Signature: #{signature.inspect}"
      false
    end
  end

  def nonce_expired?
    return true if message_generated_at.blank?

    message_generated_at < NONCE_TTL.ago
  end

  def self.find_by_address(address)
    where("LOWER(address) = ?", normalize_address(address)).limit(1).first
  end

  def self.search(term)
    sanitized_term = ActiveRecord::Base.sanitize_sql_like(term.strip.downcase)
    normalized = sanitized_term.downcase
    where("LOWER(address) LIKE ? OR LOWER(referral_code) LIKE ?", "%#{normalized}%", "%#{normalized}%")
  end

  def self.normalize_address(address)
    return nil if address.blank?

    normalized = address.to_s.downcase.strip
    normalized = "0x#{normalized}" if normalized.present? && !normalized.start_with?("0x")
    normalized
  end

  private

  def valid_ethereum_address?
    return if address.blank?

    unless Wallet.normalize_address(address).to_s.match?(ETHEREUM_ADDRESS_REGEX)
      errors.add(:address, "is not a valid Ethereum address")
    end
  end

  def normalize_address
    return if address.blank?

    self.address = Wallet.normalize_address(address)
  end

  def generate_referral_code
    return if referral_code.present?

    loop do
      self.referral_code = "ERN-" + SecureRandom.alphanumeric(6).upcase
      break unless Wallet.exists?(referral_code:)
    end
  end
end
