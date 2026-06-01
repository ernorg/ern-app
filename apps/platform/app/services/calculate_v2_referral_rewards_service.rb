# frozen_string_literal: true

class CalculateV2ReferralRewardsService < ServiceBase
  def self.backfill_all_claims
    totals = { rewards_created: 0, claims_processed: 0, contracts_processed: 0 }

    Contract.where(contract_version: 2).find_each do |contract|
      result = new(contract).call
      next if result.failed?

      totals[:contracts_processed] += 1
      totals[:rewards_created] += result.data[:rewards_created].to_i
      totals[:claims_processed] += result.data[:claims_processed].to_i
    end

    totals
  end

  def initialize(contract, claims_scope: nil)
    @contract = contract
    @claims_scope = claims_scope
  end

  def call
    return failure(error: "Contract is not V2") unless @contract.v2?

    referral_bps = Config.get_int("referral_reward_percentage_bps", default: 1000)
    rewards_created = 0
    claims = pending_claims

    claims.find_each do |claim|
      reward = calculate_for_claim(claim:, referral_bps:)
      rewards_created += 1 if reward
    end

    Rails.logger.info "[CalculateV2ReferralRewards] Created #{rewards_created} rewards for #{@contract.name} from #{claims.count} claims"
    success(rewards_created:, claims_processed: claims.count)
  rescue StandardError => e
    Rails.logger.error "[CalculateV2ReferralRewards] Failed: #{e.message}"
    failure(error: e.message)
  end

  private

  def calculate_for_claim(claim:, referral_bps:)
    referred_wallet = Wallet.find_by_address(claim.wallet_address)
    return unless referred_wallet&.locked_to_referral_id

    referral = referred_wallet.locked_to_referral
    return if referral_expired?(referral, claim.block_timestamp || claim.created_at)

    referrer_wallet = referral.referred_by_wallet
    return unless referrer_wallet

    claimed_amount = claim.amount_int
    return if claimed_amount <= 0

    referral_reward_amount = (claimed_amount * referral_bps) / 10_000
    return if referral_reward_amount.zero?

    ReferralReward.find_or_create_by!(claim:) do |reward|
      reward.referrer_wallet = referrer_wallet
      reward.referred_wallet = referred_wallet
      reward.contract = @contract
      reward.amount = referral_reward_amount.to_s
    end
  end

  def referral_expired?(referral, claimed_at)
    return false unless referral.expired_at.present?

    referral.expired_at < claimed_at
  end

  def pending_claims
    scope = @claims_scope || Claim.where(contract: @contract)
    scope.left_outer_joins(:referral_reward).where(referral_rewards: { id: nil })
  end
end
