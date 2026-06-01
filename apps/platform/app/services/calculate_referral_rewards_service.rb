# frozen_string_literal: true

# Service object to calculate referral rewards for a harvest
class CalculateReferralRewardsService < ServiceBase
  def initialize(harvest)
    @harvest = harvest
  end

  def call
    return failure(error: "Missing wallet snapshots") unless @harvest.wallet_snapshots.exists?
    return failure(error: "Missing total supply") unless @harvest.total_supply.present?

    total_supply = @harvest.total_supply_int
    user_rewards = @harvest.user_rewards

    return failure(error: "Total supply or user rewards is zero or negative") if total_supply.zero? || user_rewards <= 0

    referral_bps = get_referral_bps
    rewards_created = 0

    @harvest.wallet_snapshots.find_each do |snapshot|
      reward = calculate_reward_for_wallet(snapshot, referral_bps)
      rewards_created += 1 if reward
    end

    Rails.logger.info "[CalculateReferralRewardsService] Calculated #{rewards_created} referral rewards for harvest #{@harvest.transaction_hash}"
    success(rewards_created:)
  rescue StandardError => e
    Rails.logger.error "[CalculateReferralRewardsService] Failed to calculate referral rewards: #{e.message}"
    Rails.logger.error e.backtrace.first(5).join("\n")
    failure(error: e.message)
  end

  private

  def get_referral_bps
    Config.get_int("referral_reward_percentage_bps", default: 1000)
  end

  def referral_expired?(referral)
    return false unless referral.expired_at.present?

    referral.expired_at < Time.current
  end

  def calculate_reward_for_wallet(snapshot, referral_bps)
    referred_wallet = Wallet.find_by_address(snapshot.wallet_address)
    return unless referred_wallet
    return unless referred_wallet.locked_to_referral_id.present?

    referral = referred_wallet.locked_to_referral
    return if referral_expired?(referral)

    referrer_wallet = referral.referred_by_wallet
    return unless referrer_wallet

    # Use persisted user_rewards from snapshot (already calculated as user's share)
    # Fallback to calculating if not persisted (for backwards compatibility)
    user_share = if snapshot.user_rewards.present? && snapshot.user_rewards_int.positive?
                   snapshot.user_rewards_int
    else
                   # Calculate: (userRewards * balance) / total_supply
                   (@harvest.user_rewards * snapshot.balance_int) / @harvest.total_supply_int
    end

    # Calculate referral reward using integer math: (user_share * referral_bps) / 10_000
    referral_reward_amount = (user_share * referral_bps) / 10_000

    # Only store if amount is greater than 0
    return if referral_reward_amount.zero?

    # Create referral reward record (use find_or_create_by to avoid duplicates)
    reward = ReferralReward.find_or_create_by!(
      referrer_wallet:,
      referred_wallet:,
      harvest: @harvest
    ) do |r|
      r.amount = referral_reward_amount.to_s
    end

    unless reward.persisted?
      Rails.logger.error "[CalculateReferralRewardsService] Failed to persist referral reward: referrer_wallet_id=#{referrer_wallet.id} snapshot_id=#{snapshot.id}"
      raise "Failed to persist referral reward"
    end

    Rails.logger.info "[CalculateReferralRewardsService] Created referral reward: referrer_wallet_id=#{referrer_wallet.id} referred_wallet_id=#{referred_wallet.id} amount=#{referral_reward_amount}"
    reward
  end
end
