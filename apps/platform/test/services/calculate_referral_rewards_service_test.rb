# frozen_string_literal: true

require "test_helper"

class CalculateReferralRewardsServiceTest < ActiveSupport::TestCase
  fixtures :wallets, :referrals, :harvests, :harvest_wallet_snapshots

  # === Success Cases ===

  test "creates referral reward for wallet with locked referral" do
    result = CalculateReferralRewardsService.call(harvests(:standard))

    assert result.success?
    assert_equal 1, result.rewards_created

    reward = ReferralReward.last
    assert_equal wallets(:referrer), reward.referrer_wallet
    assert_equal wallets(:referred), reward.referred_wallet
    assert_equal harvests(:standard), reward.harvest

    # user_rewards from snapshot: 89999999999999999000 (reward_bought - fee_taken - 1 rounding reserve)
    # referral_bps = 1000 (10%)
    # referral_reward = 89999999999999999000 * 1000 / 10000 = 8999999999999999900
    assert_equal "8999999999999999900", reward.amount
  end

  test "creates rewards for multiple referred wallets" do
    result = CalculateReferralRewardsService.call(harvests(:multi_wallet))

    assert result.success?
    assert_equal 2, result.rewards_created
    assert_equal 2, ReferralReward.count

    # Each wallet's user_rewards from snapshot: 44999999999999999500
    # referral_bps = 1000 (10%)
    # referral_reward = 44999999999999999500 * 1000 / 10000 = 4499999999999999950
    ReferralReward.all.each do |reward|
      assert_equal "4499999999999999950", reward.amount
    end
  end

  test "uses configured referral bps (not harvest fee) for referral percentage" do
    # high_fee harvest has 20% harvest fee but referral_reward_percentage_bps defaults to 1000 (10%)
    result = CalculateReferralRewardsService.call(harvests(:high_fee))

    assert result.success?

    reward = ReferralReward.last
    # user_rewards from snapshot: 79999999999999999000
    # referral_bps = 1000 (10%, from Config default — independent of harvest_fee_bps)
    # referral_reward = 79999999999999999000 * 1000 / 10000 = 7999999999999999900
    assert_equal "7999999999999999900", reward.amount
  end

  test "does not create duplicate rewards for same harvest" do
    harvest = harvests(:standard)

    result1 = CalculateReferralRewardsService.call(harvest)
    result2 = CalculateReferralRewardsService.call(harvest)

    assert result1.success?
    assert result2.success?
    assert_equal 1, ReferralReward.count
  end

  # === Failure Cases ===

  test "fails when wallet snapshots are missing" do
    result = CalculateReferralRewardsService.call(harvests(:no_snapshots))

    assert result.failed?
    assert_equal "Missing wallet snapshots", result.error
  end

  test "fails when total_supply is missing" do
    harvest = harvests(:standard)
    harvest.update!(total_supply: nil)

    result = CalculateReferralRewardsService.call(harvest)

    assert result.failed?
    assert_equal "Missing total supply", result.error
  end

  test "fails when total_supply is zero" do
    result = CalculateReferralRewardsService.call(harvests(:zero_supply))

    assert result.failed?
    assert_equal "Total supply or user rewards is zero or negative", result.error
  end

  test "fails when user_rewards is zero or negative" do
    result = CalculateReferralRewardsService.call(harvests(:zero_rewards))

    assert result.failed?
    assert_equal "Total supply or user rewards is zero or negative", result.error
  end

  # === Edge Cases ===

  test "skips wallet not found in database" do
    harvest = harvests(:standard)
    harvest.wallet_snapshots.destroy_all
    harvest.wallet_snapshots.create!(
      wallet_address: "0x9999999999999999999999999999999999999999",
      balance: "1000000000000000000000"
    )

    result = CalculateReferralRewardsService.call(harvest)

    assert result.success?
    assert_equal 0, result.rewards_created
    assert_equal 0, ReferralReward.count
  end

  test "skips wallet without locked referral" do
    harvest = harvests(:standard)
    harvest.wallet_snapshots.destroy_all
    harvest.wallet_snapshots.create!(
      wallet_address: wallets(:no_referral).address,
      balance: "1000000000000000000000"
    )

    result = CalculateReferralRewardsService.call(harvest)

    assert result.success?
    assert_equal 0, result.rewards_created
    assert_equal 0, ReferralReward.count
  end

  test "skips wallet with expired referral" do
    # Make the referral expired (expired_at in the past)
    referrals(:referred_signup).update!(expired_at: 1.day.ago)

    result = CalculateReferralRewardsService.call(harvests(:standard))

    assert result.success?
    assert_equal 0, result.rewards_created
    assert_equal 0, ReferralReward.count
  end

  test "awards rewards for non-expired referral" do
    # Referral expires in the future
    referrals(:referred_signup).update!(expired_at: 1.month.from_now)

    result = CalculateReferralRewardsService.call(harvests(:standard))

    assert result.success?
    assert_equal 1, result.rewards_created
  end

  test "awards rewards when referral has no expired_at set" do
    # expired_at is nil (legacy data or not yet locked)
    referrals(:referred_signup).update!(expired_at: nil)

    result = CalculateReferralRewardsService.call(harvests(:standard))

    assert result.success?
    assert_equal 1, result.rewards_created
  end

  test "skips referral without referrer wallet" do
    referrals(:referred_signup).update!(referred_by_wallet: nil)

    result = CalculateReferralRewardsService.call(harvests(:standard))

    assert result.success?
    assert_equal 0, result.rewards_created
    assert_equal 0, ReferralReward.count
  end

  test "skips when calculated reward is zero" do
    result = CalculateReferralRewardsService.call(harvests(:tiny_balance))

    assert result.success?
    assert_equal 0, result.rewards_created
    assert_equal 0, ReferralReward.count
  end

  test "handles mixed wallets - some eligible some not" do
    harvest = harvests(:standard)
    harvest.wallet_snapshots.destroy_all
    harvest.wallet_snapshots.create!(
      wallet_address: wallets(:referred).address,
      balance: "300000000000000000000"
    )
    harvest.wallet_snapshots.create!(
      wallet_address: wallets(:no_referral).address,
      balance: "300000000000000000000"
    )
    harvest.wallet_snapshots.create!(
      wallet_address: "0x9999999999999999999999999999999999999999",
      balance: "400000000000000000000"
    )

    result = CalculateReferralRewardsService.call(harvest)

    assert result.success?
    assert_equal 1, result.rewards_created
    assert_equal 1, ReferralReward.count

    reward = ReferralReward.last
    assert_equal wallets(:referred), reward.referred_wallet
    # No user_rewards on snapshot, so fallback: (user_rewards * balance) / total_supply
    # user_rewards = 100e18 - 10e18 - 1 = 89999999999999999999
    # user_share = (89999999999999999999 * 300e18) / 1000e18 = 26999999999999999999 (integer division)
    # referral_reward = 26999999999999999999 * 1000 / 10000 = 2699999999999999999
    assert_equal "2699999999999999999", reward.amount
  end

  test "handles case-insensitive address matching" do
    harvest = harvests(:standard)
    harvest.wallet_snapshots.destroy_all
    harvest.wallet_snapshots.create!(
      wallet_address: wallets(:referred).address.upcase,
      balance: "1000000000000000000000"
    )

    result = CalculateReferralRewardsService.call(harvest)

    assert result.success?
    assert_equal 1, result.rewards_created
  end

  test "different referrers get separate rewards" do
    result = CalculateReferralRewardsService.call(harvests(:multi_wallet))

    assert result.success?
    assert_equal 2, result.rewards_created

    rewards = ReferralReward.all
    referrer_ids = rewards.map(&:referrer_wallet_id)
    assert_includes referrer_ids, wallets(:referrer).id
    assert_includes referrer_ids, wallets(:referrer_two).id
  end
end
