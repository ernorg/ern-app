# frozen_string_literal: true

require "test_helper"

class AllocateReferralRewardsServiceTest < ActiveSupport::TestCase
  setup do
    @original_allocator_key = ENV["ALLOCATOR_PRIVATE_KEY"]
    @original_rewards_distributor_address = ENV["VITE_REWARDS_DISTRIBUTOR_ADDRESS"]
    @original_wbtc_address = ENV["VITE_WBTC_ADDRESS"]
    ENV["ALLOCATOR_PRIVATE_KEY"] = "2a871d0798f97d79848a013d4936a73bf4cc922c825d33c1cf7073dff6d409c6"
    ENV["VITE_REWARDS_DISTRIBUTOR_ADDRESS"] = "0xa85233c63b9ee964add6f2cffe00fd84eb32338f"
    ENV["VITE_WBTC_ADDRESS"] = "0x9fe46736679d2d9a65f0992f2272de9f3c7fa6e0"
    Config.invalidate_all_cache
  end

  teardown do
    if @original_allocator_key
      ENV["ALLOCATOR_PRIVATE_KEY"] = @original_allocator_key
    else
      ENV.delete("ALLOCATOR_PRIVATE_KEY")
    end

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

  test "dry run aggregates rewards and does not create allocation" do
    harvest = harvests(:standard)
    second_harvest = harvests(:multi_wallet)

    create_reward(
      amount: "100",
      harvest:,
      referred_wallet: wallets(:referred),
      referrer_wallet: wallets(:referrer)
    )
    create_reward(
      amount: "200",
      harvest:,
      referred_wallet: wallets(:referred_two),
      referrer_wallet: wallets(:referrer)
    )
    create_reward(
      amount: "50",
      harvest: second_harvest,
      referred_wallet: wallets(:referred),
      referrer_wallet: wallets(:referrer)
    )

    result = AllocateReferralRewardsService.call(dry_run: true)

    assert result.success?
    assert result.dry_run
    assert_equal({ wallets(:referrer).address => "350" }, result.allocations_data)
    assert_equal 350, result.total
    assert_equal 0, RewardAllocation.count
    ReferralReward.all.each do |reward|
      assert_nil reward.reward_allocation_id
    end
  end

  test "creates allocation, links rewards, and marks confirmed" do
    harvest = harvests(:standard)

    create_reward(
      amount: "100",
      harvest:,
      referred_wallet: wallets(:referred),
      referrer_wallet: wallets(:referrer)
    )
    create_reward(
      amount: "200",
      harvest:,
      referred_wallet: wallets(:referred_two),
      referrer_wallet: wallets(:referrer_two)
    )

    EthTransactionClient.stub_any_instance(:allocate, "0xabc") do
      EthTransactionClient.stub_any_instance(:wait_for_confirmation, true) do
        result = AllocateReferralRewardsService.call

        assert result.success?
        assert_equal "0xabc", result.tx_hash
        assert_equal RewardAllocation.last, result.reward_allocation
      end
    end

    reward_allocation = RewardAllocation.last
    assert_equal "confirmed", reward_allocation.status
    assert_equal "0xabc", reward_allocation.transaction_hash
    assert_equal 2, reward_allocation.allocations_count
    assert_equal "300", reward_allocation.total_amount

    assert_equal(
      {
        wallets(:referrer).address => "100",
        wallets(:referrer_two).address => "200"
      },
      reward_allocation.allocations_data
    )

    ReferralReward.all.each do |reward|
      assert_equal reward_allocation, reward.reward_allocation
    end
  end

  private

  def create_reward(amount:, harvest:, referred_wallet:, referrer_wallet:)
    ReferralReward.create!(
      amount:,
      harvest:,
      referred_wallet:,
      referrer_wallet:
    )
  end
end
