# frozen_string_literal: true

# Job to allocate referral rewards on-chain via the RewardsDistributor contract.
# Runs weekly (configured in config/recurring.yml) and checks the time window
# before executing to prevent too-frequent allocations.
#
# Config:
#   reward_allocation_min_interval_hours - Minimum hours between allocations (default: 168 = 7 days)
#
class AllocateReferralRewardsJob < ApplicationJob
  queue_as :default
  limits_concurrency to: 1, key: "allocate_referral_rewards", on_conflict: :discard
  discard_on StandardError

  def perform
    unless can_run?
      Rails.logger.info "[AllocateReferralRewardsJob] Skipped: last allocation within time window"
      return
    end

    calculate_v2_referral_rewards

    result = AllocateReferralRewardsService.call

    if result.failed?
      Rails.logger.error "[AllocateReferralRewardsJob] Failed: #{result.error}"
      raise result.error
    end

    if result.data[:message] == "No unallocated rewards"
      Rails.logger.info "[AllocateReferralRewardsJob] No unallocated rewards to process"
      return
    end

    Rails.logger.info "[AllocateReferralRewardsJob] Success: #{result.reward_allocation&.allocations_count} allocations, tx: #{result.tx_hash}"
  end

  private

  def calculate_v2_referral_rewards
    Contract.active.where(contract_version: 2).find_each do |contract|
      result = CalculateV2ReferralRewardsService.new(contract).call
      Rails.logger.error "[AllocateReferralRewardsJob] V2 referral calc failed for #{contract.name}: #{result.error}" if result.failed?
    end
  end

  def can_run?
    last_allocation = RewardAllocation.confirmed.order(confirmed_at: :desc).first
    return true unless last_allocation

    min_interval_hours = Config.get_int("reward_allocation_min_interval_hours", default: 168)
    last_allocation.confirmed_at < min_interval_hours.hours.ago
  end
end
