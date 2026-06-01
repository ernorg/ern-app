# frozen_string_literal: true

# Service object to lock a referral to a wallet on their first deposit
class LockReferralOnFirstDeposit < ServiceBase
  def initialize(user_address, contract_event)
    @user_address = user_address
    @contract_event = contract_event
  end

  def call
    wallet = Wallet.find_by_address(@user_address)
    return failure(error: "Wallet not found") unless wallet

    return failure(error: "Already has previous deposits") if already_has_previous_deposits?
    return failure(error: "Already locked to a referral") if wallet.locked_to_referral_id.present?

    referral = wallet.referrals.order(created_at: :desc).first
    return failure(error: "No signup referral found") unless referral
    return failure(error: "Referral cookie expired") if referral_expired?(referral)
    return failure(error: "No referrer wallet") unless referral.referred_by_wallet_id.present?
    if require_referrer_deposit? && !referrer_has_deposits?(referral.referred_by_wallet)
      return failure(error: "Referrer has no deposits")
    end

    lock_referral(wallet, referral)
    success(wallet:, referral:)
  end

  private

  def already_has_previous_deposits?
    previous_deposits > 0
  end

  def previous_deposits
    @previous_deposits ||= ContractEvent
      .processed
      .by_event(ContractEvent::DEPOSIT)
      .where("LOWER(owner_address) = ?", normalized_address)
      .where.not(id: @contract_event.id)
      .count
  end

  def normalized_address
    @normalized_address ||= Wallet.normalize_address(@user_address)
  end

  def referrer_has_deposits?(referrer_wallet)
    ContractEvent
      .processed
      .by_event(ContractEvent::DEPOSIT)
      .where("LOWER(owner_address) = ?", Wallet.normalize_address(referrer_wallet.address))
      .exists?
  end

  def lock_referral(wallet, referral)
    ActiveRecord::Base.transaction do
      locked_at = Time.current
      expired_at = locked_at + referral_expiry_months.months

      wallet.update!(locked_to_referral_id: referral.id, locked_to_referral_at: locked_at)
      referral.update!(locked: true, expired_at:)
      Rails.logger.info "[LockReferralOnFirstDeposit] Locked referral #{referral.id} to wallet #{wallet.id} on first deposit, expires at #{expired_at}"
    end
  end

  def referral_expiry_months
    Config.get_int("referral_expiry_months", default: 12)
  end

  def require_referrer_deposit?
    Config.get_bool("require_referrer_deposit", default: false)
  end

  def referral_expired?(referral)
    referral.created_at < Referral.cookie_max_age.ago
  end
end
