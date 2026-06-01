# frozen_string_literal: true

require "test_helper"

class SyncHarvestsV2ServiceTest < ActiveSupport::TestCase
  CONTRACT_ADDRESS = "0xv2cc111111111111111111111111111111111111"
  USER_ONE = "0xuser1111111111111111111111111111111111111"
  USER_TWO = "0xuser2222222222222222222222222222222222222"

  setup do
    ContractEvent.where(contract_address: CONTRACT_ADDRESS).destroy_all
    Harvest.where(contract_address: CONTRACT_ADDRESS).destroy_all
  end

  test "creates harvest with wallet snapshots from V2 deposit events" do
    create_v2_deposit(USER_ONE, "1000", block: 100)
    create_v2_deposit(USER_TWO, "500", block: 110)
    harvest_event = create_harvest_event(block: 200)

    result = call_service(harvest_event)

    assert result.success?
    harvest = result.harvest

    assert_equal 2, harvest.contract_version
    assert_equal "1500", harvest.total_supply
    assert_equal 2, harvest.wallet_snapshots.count

    snapshot_one = harvest.wallet_snapshots.find_by(wallet_address: USER_ONE.downcase)
    snapshot_two = harvest.wallet_snapshots.find_by(wallet_address: USER_TWO.downcase)

    assert_equal "1000", snapshot_one.balance
    assert_nil snapshot_one.user_yield
    assert_nil snapshot_one.user_rewards

    assert_equal "500", snapshot_two.balance
  end

  test "excludes wallets that fully withdrew" do
    create_v2_deposit(USER_ONE, "1000", block: 100)
    create_v2_deposit(USER_TWO, "500", block: 110)
    create_v2_withdrawal(USER_ONE, "1000", block: 150)
    harvest_event = create_harvest_event(block: 200)

    result = call_service(harvest_event)

    assert result.success?
    harvest = result.harvest

    assert_equal "500", harvest.total_supply
    assert_equal 1, harvest.wallet_snapshots.count

    snapshot = harvest.wallet_snapshots.first
    assert_equal USER_TWO.downcase, snapshot.wallet_address
    assert_equal "500", snapshot.balance
  end

  test "only includes events up to harvest block" do
    create_v2_deposit(USER_ONE, "1000", block: 100)
    create_v2_deposit(USER_TWO, "500", block: 250) # after harvest
    harvest_event = create_harvest_event(block: 200)

    result = call_service(harvest_event)

    assert result.success?
    harvest = result.harvest

    assert_equal "1000", harvest.total_supply
    assert_equal 1, harvest.wallet_snapshots.count
  end

  test "is idempotent" do
    create_v2_deposit(USER_ONE, "1000", block: 100)
    harvest_event = create_harvest_event(block: 200)

    result1 = call_service(harvest_event)
    result2 = call_service(harvest_event)

    assert result1.success?
    assert result2.success?
    assert_equal result1.harvest.id, result2.harvest.id
    assert_equal 1, result2.harvest.wallet_snapshots.count
  end

  test "reconciles stale snapshots on re-run when wallet fully withdrew between runs" do
    create_v2_deposit(USER_ONE, "1000", block: 100)
    create_v2_deposit(USER_TWO, "500", block: 110)
    harvest_event = create_harvest_event(block: 200)

    result1 = call_service(harvest_event)
    assert result1.success?
    harvest = result1.harvest
    assert_equal 2, harvest.wallet_snapshots.count

    create_v2_withdrawal(USER_ONE, "1000", block: 150)

    result2 = call_service(harvest_event)
    assert result2.success?
    harvest.reload

    assert_equal "500", harvest.total_supply

    snapshot_one = harvest.wallet_snapshots.find_by(wallet_address: USER_ONE.downcase)
    assert_equal "0", snapshot_one.balance

    snapshot_two = harvest.wallet_snapshots.find_by(wallet_address: USER_TWO.downcase)
    assert_equal "500", snapshot_two.balance
  end

  test "handles no deposits" do
    harvest_event = create_harvest_event(block: 200)

    result = call_service(harvest_event)

    assert result.success?
    assert_equal "0", result.harvest.total_supply
    assert_equal 0, result.harvest.wallet_snapshots.count
  end

  private

  def create_v2_deposit(owner, shares, block:, contract: CONTRACT_ADDRESS)
    ContractEvent.create!(
      event_name: ContractEvent::V2_DEPOSIT,
      transaction_hash: "0x#{SecureRandom.hex(32)}",
      block_hash: "0x#{SecureRandom.hex(32)}",
      block_number: block,
      log_index: rand(100),
      contract_address: contract,
      args: { "owner" => owner, "shares" => shares, "assets" => shares }
    )
  end

  def create_v2_withdrawal(owner, shares, block:, contract: CONTRACT_ADDRESS)
    ContractEvent.create!(
      event_name: ContractEvent::V2_WITHDRAW,
      transaction_hash: "0x#{SecureRandom.hex(32)}",
      block_hash: "0x#{SecureRandom.hex(32)}",
      block_number: block,
      log_index: rand(100),
      contract_address: contract,
      args: { "owner" => owner, "shares" => shares, "assets" => shares }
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
        "streamDuration" => "86400"
      }
    )
  end

  def call_service(harvest_event)
    SyncHarvestsV2Service.call(
      harvest_event,
      harvest_event.args["underlyingYield"],
      harvest_event.args["rewardBought"],
      harvest_event.args["feeTaken"],
      harvest_event.args["streamDuration"]
    )
  end
end
