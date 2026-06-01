# frozen_string_literal: true

# Service to allocate referral rewards on-chain via the RewardsDistributor contract.
# Aggregates all unallocated referral rewards by wallet, creates a RewardAllocation record,
# sends the transaction, and marks rewards as allocated on success.
#
# Delegates transaction signing/sending to EthTransactionClient for shared gas estimation,
# gas price cap, advisory lock, and chain ID validation.
#
# Usage:
#   result = AllocateReferralRewardsService.call
#   result = AllocateReferralRewardsService.call(dry_run: true)
#
class AllocateReferralRewardsService < ServiceBase
  def initialize(dry_run: false)
    @dry_run = dry_run
  end

  def call
    unallocated_rewards = ReferralReward.unallocated.includes(:referrer_wallet)

    return success(message: "No unallocated rewards") if unallocated_rewards.empty?

    # Aggregate by wallet address
    rewards_by_wallet = aggregate_rewards(unallocated_rewards)
    reward_ids_by_wallet = group_reward_ids(unallocated_rewards)

    # Build allocations data for the contract
    allocations_data = rewards_by_wallet.transform_values(&:to_s)
    total_amount = rewards_by_wallet.values.sum

    if @dry_run
      Rails.logger.info "[AllocateReferralRewards] DRY RUN: Would allocate #{rewards_by_wallet.size} users, total: #{total_amount}"
      return success(dry_run: true, allocations_data:, total: total_amount)
    end

    # Create RewardAllocation record first (pending status)
    reward_allocation = create_reward_allocation(allocations_data, total_amount)

    # Link referral rewards to this allocation
    link_referral_rewards(reward_ids_by_wallet, reward_allocation)

    begin
      # Send transaction
      tx_hash = send_allocation_transaction(allocations_data)
      reward_allocation.mark_submitted!(tx_hash)

      # Wait for confirmation
      tx_client.wait_for_confirmation(tx_hash)
      reward_allocation.mark_confirmed!

      Rails.logger.info "[AllocateReferralRewards] Confirmed: #{reward_allocation.allocations_count} allocations, tx: #{tx_hash}"
      success(reward_allocation:, tx_hash:)
    rescue StandardError => e
      reward_allocation.mark_failed!(e.message)
      # Unlink referral rewards on failure so they can be retried
      unlink_referral_rewards(reward_allocation)
      raise
    end
  rescue StandardError => e
    Rails.logger.error "[AllocateReferralRewards] Failed: #{e.message}"
    Rails.logger.error e.backtrace.first(10).join("\n")
    failure(error: e.message)
  end

  private

  def aggregate_rewards(rewards)
    rewards.each_with_object(Hash.new(0)) do |reward, hash|
      hash[reward.referrer_wallet.address] += reward.amount_int
    end
  end

  def group_reward_ids(rewards)
    rewards.each_with_object(Hash.new { |h, k| h[k] = [] }) do |reward, hash|
      hash[reward.referrer_wallet.address] << reward.id
    end
  end

  def create_reward_allocation(allocations_data, total_amount)
    RewardAllocation.create!(
      status: "pending",
      total_amount: total_amount.to_s,
      allocations_count: allocations_data.size,
      allocations_data:
    )
  end

  def link_referral_rewards(reward_ids_by_wallet, reward_allocation)
    all_ids = reward_ids_by_wallet.values.flatten
    ReferralReward.where(id: all_ids).update_all(reward_allocation_id: reward_allocation.id)
  end

  def unlink_referral_rewards(reward_allocation)
    reward_allocation.referral_rewards.update_all(reward_allocation_id: nil)
  end

  def send_allocation_transaction(allocations_data)
    tx_client.allocate(
      rewards_distributor_address,
      token: reward_token_address,
      allocations: allocations_data
    )
  end

  # Configuration helpers

  def rewards_distributor_address
    @rewards_distributor_address ||= ENV.fetch("VITE_REWARDS_DISTRIBUTOR_ADDRESS") do
      raise "Missing env: VITE_REWARDS_DISTRIBUTOR_ADDRESS"
    end
  end

  def reward_token_address
    @reward_token_address ||= ENV.fetch("VITE_WBTC_ADDRESS") do
      raise "Missing env: VITE_WBTC_ADDRESS"
    end
  end

  def allocator_private_key
    @allocator_private_key ||= ENV.fetch("ALLOCATOR_PRIVATE_KEY") do
      raise "Missing env: ALLOCATOR_PRIVATE_KEY"
    end
  end

  def chain_id
    @chain_id ||= Config.get_int("chain_id", default: 1)
  end

  def tx_client
    @tx_client ||= EthTransactionClient.new(
      private_key: allocator_private_key,
      chain_id:
    )
  end
end
