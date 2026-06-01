# frozen_string_literal: true

require "test_helper"

class SyncHarvestsServiceTest < ActiveSupport::TestCase
  CONTRACT_ADDRESS = "0xcccc111111111111111111111111111111111111"
  USER_ONE = "0xuser1111111111111111111111111111111111111"
  USER_TWO = "0xuser2222222222222222222222222222222222222"

  setup do
    # Clean up any existing events and harvests for our test contract
    ContractEvent.where(contract_address: CONTRACT_ADDRESS).destroy_all
    Harvest.where(contract_address: CONTRACT_ADDRESS).destroy_all
  end

  # === Success Cases ===

  test "creates harvest with single deposit" do
    create_deposit(USER_ONE, "1000000000000000000000", block: 100) # 1000 tokens
    harvest_event = create_harvest_event(block: 200)

    result = call_service(harvest_event)

    assert result.success?
    harvest = result.harvest

    assert_equal "1000000000000000000000", harvest.total_supply
    assert_equal 1, harvest.wallet_snapshots.count

    snapshot = harvest.wallet_snapshots.first
    assert_equal USER_ONE.downcase, snapshot.wallet_address
    assert_equal "1000000000000000000000", snapshot.balance
    assert_in_delta 100.0, snapshot.percentage, 0.01
  end

  test "creates harvest with multiple deposits from same user" do
    create_deposit(USER_ONE, "500000000000000000000", block: 100)  # 500 tokens
    create_deposit(USER_ONE, "300000000000000000000", block: 150)  # 300 tokens
    harvest_event = create_harvest_event(block: 200)

    result = call_service(harvest_event)

    assert result.success?
    harvest = result.harvest

    assert_equal "800000000000000000000", harvest.total_supply
    assert_equal 1, harvest.wallet_snapshots.count

    snapshot = harvest.wallet_snapshots.first
    assert_equal "800000000000000000000", snapshot.balance
  end

  test "creates harvest with multiple users" do
    create_deposit(USER_ONE, "600000000000000000000", block: 100)  # 600 tokens (60%)
    create_deposit(USER_TWO, "400000000000000000000", block: 150)  # 400 tokens (40%)
    harvest_event = create_harvest_event(block: 200)

    result = call_service(harvest_event)

    assert result.success?
    harvest = result.harvest

    assert_equal "1000000000000000000000", harvest.total_supply
    assert_equal 2, harvest.wallet_snapshots.count

    user_one_snapshot = harvest.wallet_snapshots.find_by(wallet_address: USER_ONE.downcase)
    user_two_snapshot = harvest.wallet_snapshots.find_by(wallet_address: USER_TWO.downcase)

    assert_equal "600000000000000000000", user_one_snapshot.balance
    assert_in_delta 60.0, user_one_snapshot.percentage, 0.01

    assert_equal "400000000000000000000", user_two_snapshot.balance
    assert_in_delta 40.0, user_two_snapshot.percentage, 0.01
  end

  test "calculates balance after partial withdrawal" do
    create_deposit(USER_ONE, "1000000000000000000000", block: 100)  # 1000 tokens
    create_withdrawal(USER_ONE, "300000000000000000000", block: 150) # -300 tokens
    harvest_event = create_harvest_event(block: 200)

    result = call_service(harvest_event)

    assert result.success?
    harvest = result.harvest

    assert_equal "700000000000000000000", harvest.total_supply

    snapshot = harvest.wallet_snapshots.first
    assert_equal "700000000000000000000", snapshot.balance
  end

  test "calculates balance after withdrawal with fee" do
    # Solidity: _burn(msg.sender, amount) where amount = amountAfterFee + fee
    # Withdraw event emits (user, amountAfterFee, fee)
    # Shares burned = 300e18 + 3e18 = 303e18
    create_deposit(USER_ONE, "1000000000000000000000", block: 100)  # 1000 tokens
    create_withdrawal(USER_ONE, "300000000000000000000", block: 150, fee: "3000000000000000000") # amountAfterFee=300, fee=3
    harvest_event = create_harvest_event(block: 200)

    result = call_service(harvest_event)

    assert result.success?
    harvest = result.harvest

    # Balance should be 1000 - (300 + 3) = 697 tokens
    assert_equal "697000000000000000000", harvest.total_supply

    snapshot = harvest.wallet_snapshots.first
    assert_equal "697000000000000000000", snapshot.balance
  end

  test "excludes user who fully withdrew" do
    create_deposit(USER_ONE, "1000000000000000000000", block: 100)
    create_deposit(USER_TWO, "500000000000000000000", block: 110)
    create_withdrawal(USER_ONE, "1000000000000000000000", block: 150) # Full withdrawal
    harvest_event = create_harvest_event(block: 200)

    result = call_service(harvest_event)

    assert result.success?
    harvest = result.harvest

    assert_equal "500000000000000000000", harvest.total_supply
    assert_equal 1, harvest.wallet_snapshots.count

    snapshot = harvest.wallet_snapshots.first
    assert_equal USER_TWO.downcase, snapshot.wallet_address
    assert_equal "500000000000000000000", snapshot.balance
  end

  test "only includes events up to harvest block" do
    create_deposit(USER_ONE, "1000000000000000000000", block: 100)
    create_deposit(USER_TWO, "500000000000000000000", block: 250) # After harvest block
    harvest_event = create_harvest_event(block: 200)

    result = call_service(harvest_event)

    assert result.success?
    harvest = result.harvest

    # User two's deposit should not be included
    assert_equal "1000000000000000000000", harvest.total_supply
    assert_equal 1, harvest.wallet_snapshots.count
  end

  test "calculates user yield and rewards proportionally" do
    create_deposit(USER_ONE, "750000000000000000000", block: 100)  # 75%
    create_deposit(USER_TWO, "250000000000000000000", block: 110)  # 25%
    harvest_event = create_harvest_event(block: 200)

    # underlying_yield: 100, reward_bought: 200, fee_taken: 20
    # Matches Solidity: userRewards = rewardReceived - protocolFee - 1 = 200e18 - 20e18 - 1
    # Contract CRPS = (userRewards * 1e18) / totalSupply
    #              = (179999999999999999999 * 1e18) / 1000e18
    #              = 179999999999999999 (integer division)
    # Per-user via _claimableYield:
    #   accumulated  = (crps * shares) / 1e18
    #   last_accum   = (0 * shares) / 1e18 = 0  (first harvest)
    #   user_rewards = accumulated - last_accum
    result = SyncHarvestsService.call(
      harvest_event,
      "100000000000000000000",  # underlying_yield: 100 tokens
      "200000000000000000000",  # reward_bought: 200 tokens
      "20000000000000000000",   # fee_taken: 20 tokens
      "179999999999999999"      # cumulative_reward_per_share (matches contract integer division)
    )

    assert result.success?
    harvest = result.harvest

    user_one_snapshot = harvest.wallet_snapshots.find_by(wallet_address: USER_ONE.downcase)
    user_two_snapshot = harvest.wallet_snapshots.find_by(wallet_address: USER_TWO.downcase)

    # User one (75%): yield uses same 1e18 precision, rewards include -1 rounding reserve
    assert_equal "75000000000000000000", user_one_snapshot.user_yield
    assert_equal "134999999999999999250", user_one_snapshot.user_rewards

    # User two (25%): yield uses same 1e18 precision, rewards include -1 rounding reserve
    assert_equal "25000000000000000000", user_two_snapshot.user_yield
    assert_equal "44999999999999999750", user_two_snapshot.user_rewards
  end

  test "is idempotent - does not create duplicate harvest" do
    create_deposit(USER_ONE, "1000000000000000000000", block: 100)
    harvest_event = create_harvest_event(block: 200)

    result1 = call_service(harvest_event)
    result2 = call_service(harvest_event)

    assert result1.success?
    assert result2.success?
    assert_equal result1.harvest.id, result2.harvest.id
    assert_equal 1, Harvest.where(transaction_hash: harvest_event.transaction_hash).count
  end

  # === Edge Cases ===

  test "handles no deposits - empty harvest" do
    harvest_event = create_harvest_event(block: 200)

    result = call_service(harvest_event)

    assert result.success?
    harvest = result.harvest

    assert_equal "0", harvest.total_supply
    assert_equal 0, harvest.wallet_snapshots.count
  end

  test "handles case-insensitive addresses" do
    # Create deposit with uppercase address
    create_deposit(USER_ONE.upcase, "1000000000000000000000", block: 100)
    harvest_event = create_harvest_event(block: 200)

    result = call_service(harvest_event)

    assert result.success?
    harvest = result.harvest

    # Should normalize and aggregate correctly
    assert_equal 1, harvest.wallet_snapshots.count
  end

  test "only considers events for the same contract" do
    other_contract = "0xother1111111111111111111111111111111111"

    create_deposit(USER_ONE, "1000000000000000000000", block: 100)
    create_deposit(USER_TWO, "500000000000000000000", block: 110, contract: other_contract)
    harvest_event = create_harvest_event(block: 200)

    result = call_service(harvest_event)

    assert result.success?
    harvest = result.harvest

    # User two's deposit on other contract should not be included
    assert_equal "1000000000000000000000", harvest.total_supply
    assert_equal 1, harvest.wallet_snapshots.count
  end

  test "stores harvest event reference" do
    create_deposit(USER_ONE, "1000000000000000000000", block: 100)
    harvest_event = create_harvest_event(block: 200)

    result = call_service(harvest_event)

    assert result.success?
    assert_equal harvest_event.id, result.harvest.contract_event_id
  end

  private

  def create_deposit(user, amount, block:, contract: CONTRACT_ADDRESS)
    ContractEvent.create!(
      event_name: ContractEvent::DEPOSIT,
      transaction_hash: "0x#{SecureRandom.hex(32)}",
      block_hash: "0x#{SecureRandom.hex(32)}",
      block_number: block,
      log_index: rand(100),
      contract_address: contract,
      args: { "user" => user, "amount" => amount }
    )
  end

  def create_withdrawal(user, amount, block:, fee: "0", contract: CONTRACT_ADDRESS)
    ContractEvent.create!(
      event_name: ContractEvent::WITHDRAW,
      transaction_hash: "0x#{SecureRandom.hex(32)}",
      block_hash: "0x#{SecureRandom.hex(32)}",
      block_number: block,
      log_index: rand(100),
      contract_address: contract,
      args: { "user" => user, "amount" => amount, "fee" => fee }
    )
  end

  def create_harvest_event(block:, contract: CONTRACT_ADDRESS)
    ContractEvent.create!(
      event_name: ContractEvent::HARVEST,
      transaction_hash: "0x#{SecureRandom.hex(32)}",
      block_hash: "0x#{SecureRandom.hex(32)}",
      block_number: block,
      log_index: rand(100),
      contract_address: contract,
      args: {
        "underlyingYield" => "50000000000000000000",
        "rewardBought" => "100000000000000000000",
        "feeTaken" => "10000000000000000000",
        "cumulativeRewardPerShare" => "1000000000000000000"
      }
    )
  end

  def call_service(harvest_event)
    SyncHarvestsService.call(
      harvest_event,
      harvest_event.args["underlyingYield"],
      harvest_event.args["rewardBought"],
      harvest_event.args["feeTaken"],
      harvest_event.args["cumulativeRewardPerShare"]
    )
  end
end
