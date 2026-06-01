# frozen_string_literal: true

require "test_helper"

# Integration tests for HarvestJob that run against a real Anvil blockchain.
#
# Prerequisites:
#   1. Start Anvil: `anvil` (contracts are auto-deployed in setup)
#
# Run these tests with:
#   bin/rails test test/integration/harvest_job_integration_test.rb
#
class HarvestJobIntegrationTest < ActiveSupport::TestCase
  parallelize(workers: 1)
  include AnvilHelper
  include ActiveJob::TestHelper

  def setup
    skip_unless_anvil
    deploy_v1_contracts!

    @anvil_snapshot_id = snapshot_anvil
    setup_anvil_env

    @usdc_contract = create_anvil_usdc_contract
    @usdt_contract = create_anvil_usdt_contract

    @usdc_contract.update!(last_harvest_at: nil)
    @usdt_contract.update!(last_harvest_at: nil)

    Config.find_or_create_by!(name: "eth_rpc_url") do |config|
      config.value = ANVIL_URL
    end.update!(value: ANVIL_URL)
  end

  def teardown
    revert_anvil(@anvil_snapshot_id) if @anvil_snapshot_id

    Contract.where(name: [ "anvilUSDC", "anvilUSDT", "invalidContract" ]).delete_all
    Config.where(name: "eth_rpc_url").destroy_all
  end

  # === Basic Connectivity Tests ===

  test "can connect to Anvil and check canHarvest" do
    client = EthTransactionClient.new(
      private_key: HARVESTER_PRIVATE_KEY,
      rpc_url: ANVIL_URL
    )

    can_harvest, yield_amount = client.can_harvest?(@usdc_contract.address)

    assert [ true, false ].include?(can_harvest), "canHarvest should return boolean"
    assert yield_amount.is_a?(Integer), "yield_amount should be an integer"
  end

  test "harvester address is correctly derived from private key" do
    client = EthTransactionClient.new(
      private_key: HARVESTER_PRIVATE_KEY,
      rpc_url: ANVIL_URL
    )

    expected_address = "0xa0ee7a142d267c1f36714e4a8f75612f20a79720"

    assert_equal expected_address, client.address
  end

  # === Harvest Flow Tests ===

  test "harvest job harvest the yield and updates the contract last_harvest_at" do
    client = EthTransactionClient.new(
      private_key: HARVESTER_PRIVATE_KEY,
      rpc_url: ANVIL_URL
    )

    generate_yield_via_rpc(CONTRACT_ADDRESSES[:ern_usdc], 500_000_000)

    can_harvest, yield_amount = client.can_harvest?(@usdc_contract.address)

    assert can_harvest, "canHarvest should return true"
    assert yield_amount.positive?, "yield_amount should be positive"

    old_harvest_at = @usdc_contract.last_harvest_at

    fresh_rates = {
      "WBTC" => { price: 112_754.0, last_updated_at: Time.current },
      "USDC" => { price: 0.99999999, last_updated_at: Time.current }
    }
    AlchemyPricesClient.stub_any_instance(:exchange_rates_with_timestamps, fresh_rates) do
      HarvestJob.perform_now(@usdc_contract)
    end

    assert @usdc_contract.reload.last_harvest_at != old_harvest_at, "last_harvest_at should be updated"
    assert @usdc_contract.reload.last_harvest_at > 1.minute.ago, "last_harvest_at should be recent"

    can_harvest, yield_amount = client.can_harvest?(@usdc_contract.address)

    assert !can_harvest, "canHarvest should return false"
    assert yield_amount.zero?, "yield_amount should be zero"
  end

  # === Dispatcher Integration Test ===

  test "dispatcher and harvest job work together" do
    @usdc_contract.update!(last_harvest_at: nil)

    assert_enqueued_with(job: HarvestJob, args: [ @usdc_contract ]) do
      HarvestDispatcherJob.perform_now
    end
  end

  # === Error Handling Tests ===

  test "handles invalid contract address gracefully" do
    invalid_contract = Contract.create!(
      name: "invalidContract",
      address: "0x0000000000000000000000000000000000000001",
      underlying_asset: "USDC",
      decimals: 6,
      active: true
    )

    assert_nothing_raised do
      HarvestJob.perform_now(invalid_contract)
    end

    invalid_contract.reload
    assert_nil invalid_contract.last_harvest_at
  ensure
    invalid_contract&.delete
  end
end
