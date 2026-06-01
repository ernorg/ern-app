# frozen_string_literal: true

require "test_helper"

# Integration tests for AllocateReferralRewardsJob that run against a real Anvil blockchain.
#
# Prerequisites:
#   1. Start Anvil: `anvil`
#   2. Deploy contracts: `cd contracts/script && ./anvil-deploy.sh`
#
# Run these tests with:
#   bin/rails test test/integration/allocate_referral_rewards_job_integration_test.rb
#
class AllocateReferralRewardsJobIntegrationTest < ActiveSupport::TestCase
  # Integration tests share a single Anvil blockchain and must not run in parallel
  parallelize(workers: 1)
  include AnvilHelper
  include ActiveJob::TestHelper

  def setup
    skip_unless_anvil
    setup_anvil_env
    @original_rewards_distributor_address = ENV["VITE_REWARDS_DISTRIBUTOR_ADDRESS"]
    @original_wbtc_address = ENV["VITE_WBTC_ADDRESS"]

    # Use Anvil account 0 (deployer) which has DISTRIBUTOR_ROLE on the RewardsDistributor
    ENV["ALLOCATOR_PRIVATE_KEY"] = MAIN_DEV_WALLET_PK

    # Configure contract addresses matching the Anvil deployment
    @rewards_distributor_address = CONTRACT_ADDRESSES[:rewards_distributor]
    ENV["VITE_REWARDS_DISTRIBUTOR_ADDRESS"] = @rewards_distributor_address
    ENV["VITE_WBTC_ADDRESS"] = CONTRACT_ADDRESSES[:wbtc]

    @chain_id_config = Config.find_or_create_by!(name: "chain_id") do |c|
      c.value = "31337"
    end
    @chain_id_config.update!(value: "31337")

    @eth_rpc_config = Config.find_or_create_by!(name: "eth_rpc_url") do |c|
      c.value = ANVIL_URL
    end
    @eth_rpc_config.update!(value: ANVIL_URL)

    # Clear any existing reward allocations so can_run? passes
    RewardAllocation.destroy_all
    ReferralReward.destroy_all
  end

  def teardown
    Config.where(name: %w[chain_id eth_rpc_url]).destroy_all
    RewardAllocation.destroy_all
    ReferralReward.destroy_all
    ENV.delete("ALLOCATOR_PRIVATE_KEY")
    if @original_rewards_distributor_address
      ENV["VITE_REWARDS_DISTRIBUTOR_ADDRESS"] = @original_rewards_distributor_address
    else
      ENV.delete("VITE_REWARDS_DISTRIBUTOR_ADDRESS")
    end
    if @original_wbtc_address
      ENV["VITE_WBTC_ADDRESS"] = @original_wbtc_address
    else
      ENV.delete("VITE_WBTC_ADDRESS")
    end
  end

  # === Basic Flow Tests ===

  test "job skips when no unallocated rewards exist" do
    assert_nothing_raised do
      AllocateReferralRewardsJob.perform_now
    end

    assert_equal 0, RewardAllocation.count
  end

  test "job skips when last allocation is within minimum interval" do
    # Create a confirmed allocation from recently
    RewardAllocation.create!(
      status: "confirmed",
      total_amount: "100",
      allocations_count: 1,
      allocations_data: { "0x1111111111111111111111111111111111111111" => "100" },
      confirmed_at: 1.hour.ago
    )

    create_test_referral_reward(amount: "50")

    assert_nothing_raised do
      AllocateReferralRewardsJob.perform_now
    end

    # Should still be only the original allocation (job skipped)
    assert_equal 1, RewardAllocation.count
  end

  # === On-chain Allocation Tests ===

  test "job allocates rewards on-chain and creates confirmed allocation" do
    reward = create_test_referral_reward(amount: "1000")

    # Verify claimable tokens exist
    tx_client = EthTransactionClient.new(
      private_key: ENV["ALLOCATOR_PRIVATE_KEY"],
      rpc_url: ANVIL_URL
    )

    # Make sure there is no claimable tokens
    tx_client.claim_for(@rewards_distributor_address, ENV.fetch("VITE_WBTC_ADDRESS"), [reward.referrer_wallet.address])

    claimable, amount = tx_client.claimable?(@rewards_distributor_address, ENV.fetch("VITE_WBTC_ADDRESS"), reward.referrer_wallet.address)
    assert !claimable, "Claimable should be false"
    assert_equal 0, amount, "Amount should be 0"

    assert_nothing_raised do
      AllocateReferralRewardsJob.perform_now
    end

    allocation = RewardAllocation.last
    assert_not_nil allocation, "Should have created a RewardAllocation"
    assert_equal "confirmed", allocation.status
    assert_equal 1, allocation.allocations_count
    assert_equal "1000", allocation.total_amount
    assert allocation.transaction_hash.present?, "Should have a transaction hash"
    assert allocation.confirmed_at.present?, "Should have confirmed_at timestamp"

    claimable, amount = tx_client.claimable?(@rewards_distributor_address, ENV.fetch("VITE_WBTC_ADDRESS"), reward.referrer_wallet.address)

    assert claimable, "Claimable should be true"
    assert_equal 1000, amount, "Amount should be the sum of the old and new amounts"

    # Referral reward should be linked to the allocation
    reward.reload
    assert_equal allocation, reward.reward_allocation
  end

  test "job aggregates multiple rewards per wallet" do
    referrer = wallets(:referrer)
    harvest = harvests(:standard)

    create_test_referral_reward(
      amount: "500",
      harvest:,
      referrer_wallet: referrer,
      referred_wallet: wallets(:referred)
    )
    create_test_referral_reward(
      amount: "300",
      harvest: harvests(:multi_wallet),
      referrer_wallet: referrer,
      referred_wallet: wallets(:referred_two)
    )

    assert_nothing_raised do
      AllocateReferralRewardsJob.perform_now
    end

    allocation = RewardAllocation.last
    assert_not_nil allocation
    assert_equal "confirmed", allocation.status
    assert_equal 1, allocation.allocations_count
    assert_equal "800", allocation.total_amount
    assert_equal({ referrer.address => "800" }, allocation.allocations_data)

    assert ReferralReward.unallocated.empty?, "All rewards should be allocated"
  end

  test "job allocates rewards across multiple wallets" do
    create_test_referral_reward(
      amount: "100",
      referrer_wallet: wallets(:referrer),
      referred_wallet: wallets(:referred)
    )
    create_test_referral_reward(
      amount: "200",
      referrer_wallet: wallets(:referrer_two),
      referred_wallet: wallets(:referred_two)
    )

    assert_nothing_raised do
      AllocateReferralRewardsJob.perform_now
    end

    allocation = RewardAllocation.last
    assert_not_nil allocation
    assert_equal "confirmed", allocation.status
    assert_equal 2, allocation.allocations_count
    assert_equal "300", allocation.total_amount
    assert allocation.transaction_hash.present?

    assert_equal 0, ReferralReward.unallocated.count
  end

  # === Error Handling Tests ===

  test "job discards on error when rewards distributor env is missing" do
    create_test_referral_reward(amount: "100")

    # Remove required env var so the service raises before sending a transaction
    ENV.delete("VITE_REWARDS_DISTRIBUTOR_ADDRESS")

    # The job has `discard_on StandardError`, so it should not raise
    assert_nothing_raised do
      AllocateReferralRewardsJob.perform_now
    end

    # Service failed before creating an allocation, so none should exist
    assert_equal 1, RewardAllocation.count
    assert_equal "failed", RewardAllocation.last.status

    # Rewards should remain unallocated so they can be retried
    assert ReferralReward.all.all? { |r| r.reward_allocation_id.nil? },
      "Rewards should remain unallocated after failure"
  end

  private

  def create_test_referral_reward(amount:, harvest: nil, referrer_wallet: nil, referred_wallet: nil)
    harvest ||= harvests(:standard)
    referrer_wallet ||= wallets(:referrer)
    referred_wallet ||= wallets(:referred)

    ReferralReward.create!(
      amount:,
      harvest:,
      referrer_wallet:,
      referred_wallet:
    )
  end
end
