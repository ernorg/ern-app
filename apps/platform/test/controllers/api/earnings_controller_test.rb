# frozen_string_literal: true

require "test_helper"

class Api::EarningsControllerTest < ActionDispatch::IntegrationTest
  def setup
    @wallet = wallets(:user)
    @contract = contracts(:usdc_contract)
    Rails.cache.clear
  end

  test "GET /api/earnings requires authentication" do
    get api_earnings_path
    assert_response :unauthorized

    json_response = JSON.parse(response.body)
    assert_equal "Unauthorized", json_response["error"]
  end

  test "GET /api/earnings returns earnings and usd value for authenticated wallet" do
    sign_in_as(@wallet)

    create_harvest_snapshot_for_wallet(user_rewards: "100000000", block_number: 1_000_001) # 1.0 wBTC
    create_harvest_snapshot_for_wallet(user_rewards: "200000000", block_number: 1_000_002) # 2.0 wBTC

    AlchemyPricesClient.stub_any_instance(:exchange_rates, { "WBTC" => 100_000.0, "USDC" => 1.0, "USDT" => 1.0 }) do
      get api_earnings_path
    end

    assert_response :ok

    json_response = JSON.parse(response.body)
    assert_equal 3.0, json_response["total_wbtc_earned"]
    assert_equal 300_000.0, json_response["usd_value"]
  end

  private

  def sign_in_as(wallet)
    get test_login_path(wallet_id: wallet.id)
    assert_response :ok
  end

  def create_harvest_snapshot_for_wallet(user_rewards:, block_number:)
    harvest = Harvest.create!(
      transaction_hash: "0x#{SecureRandom.hex(32)}",
      block_hash: "0x#{SecureRandom.hex(32)}",
      block_number:,
      block_timestamp: Time.current,
      contract_address: @contract.address,
      underlying_yield: "0",
      reward_bought: "100000000",
      fee_taken: "0",
      cumulative_reward_per_share: "0",
      total_supply: "100000000",
      harvest_fee_bps: 0
    )

    HarvestWalletSnapshot.create!(
      harvest:,
      wallet_address: @wallet.address,
      balance: "100000000",
      user_yield: "0",
      user_rewards:
    )
  end
end
