# frozen_string_literal: true

require "test_helper"

class Api::TransactionsControllerTest < ActionDispatch::IntegrationTest
  def setup
    @wallet = wallets(:user)
    @contract = contracts(:usdc_contract)

    # Create contract events for the wallet
    @deposit_event = ContractEvent.create!(
      event_name: ContractEvent::DEPOSIT,
      contract_address: @contract.address,
      caller_address: @wallet.address,
      owner_address: @wallet.address,
      transaction_hash: "0x#{SecureRandom.hex(32)}",
      block_hash: "0x#{SecureRandom.hex(32)}",
      block_number: 100,
      log_index: 0,
      block_timestamp: 2.days.ago,
      args: { "user" => @wallet.address, "amount" => 1_000_000 } # 1 USDC (6 decimals)
    )

    @withdraw_event = ContractEvent.create!(
      event_name: ContractEvent::WITHDRAW,
      contract_address: @contract.address,
      caller_address: @wallet.address,
      owner_address: @wallet.address,
      transaction_hash: "0x#{SecureRandom.hex(32)}",
      block_hash: "0x#{SecureRandom.hex(32)}",
      block_number: 200,
      log_index: 0,
      block_timestamp: 1.day.ago,
      args: { "user" => @wallet.address, "amount" => 500_000 } # 0.5 USDC
    )

    @yield_event = ContractEvent.create!(
      event_name: ContractEvent::YIELD_CLAIMED,
      contract_address: @contract.address,
      caller_address: @wallet.address,
      owner_address: @wallet.address,
      transaction_hash: "0x#{SecureRandom.hex(32)}",
      block_hash: "0x#{SecureRandom.hex(32)}",
      block_number: 300,
      log_index: 0,
      block_timestamp: 1.hour.ago,
      args: { "user" => @wallet.address, "amount" => 10_000 } # 0.0001 wBTC (8 decimals)
    )
  end

  # Authentication tests

  test "GET /api/transactions requires authentication" do
    get api_transactions_path
    assert_response :unauthorized

    json_response = JSON.parse(response.body)
    assert_equal "Unauthorized", json_response["error"]
  end

  # Index action tests

  test "GET /api/transactions returns transactions for authenticated wallet" do
    sign_in_as(@wallet)

    get api_transactions_path
    assert_response :ok

    json_response = JSON.parse(response.body)
    assert json_response.key?("transactions")
    assert json_response.key?("total_count")
    assert_equal 3, json_response["total_count"]
    assert_equal 3, json_response["transactions"].length
  end

  test "GET /api/transactions returns transactions ordered by most recent first" do
    sign_in_as(@wallet)

    get api_transactions_path
    assert_response :ok

    json_response = JSON.parse(response.body)
    transactions = json_response["transactions"]

    # Yield (block 300) should come before Withdraw (200) before Deposit (100)
    assert_equal "yield_claimed", transactions[0]["type"]
    assert_equal "withdraw", transactions[1]["type"]
    assert_equal "deposit", transactions[2]["type"]
  end

  test "GET /api/transactions returns correct transaction structure" do
    sign_in_as(@wallet)

    get api_transactions_path
    assert_response :ok

    json_response = JSON.parse(response.body)
    transaction = json_response["transactions"].find { |t| t["type"] == "deposit" }

    assert_not_nil transaction["id"]
    assert_equal "deposit", transaction["type"]
    assert_not_nil transaction["amount"]
    assert_equal "USDC", transaction["asset"]
    assert_not_nil transaction["date"]
    assert_equal @deposit_event.transaction_hash, transaction["tx_hash"]
  end

  test "GET /api/transactions formats deposit amount correctly" do
    sign_in_as(@wallet)

    get api_transactions_path
    assert_response :ok

    json_response = JSON.parse(response.body)
    deposit = json_response["transactions"].find { |t| t["type"] == "deposit" }

    # 1_000_000 / 10^6 = 1.0
    assert_equal 1.0, deposit["amount"]
  end

  test "GET /api/transactions formats withdraw amount correctly" do
    sign_in_as(@wallet)

    get api_transactions_path
    assert_response :ok

    json_response = JSON.parse(response.body)
    withdraw = json_response["transactions"].find { |t| t["type"] == "withdraw" }

    # 500_000 / 10^6 = 0.5
    assert_equal 0.5, withdraw["amount"]
  end

  test "GET /api/transactions formats yield_claimed amount with wBTC decimals" do
    sign_in_as(@wallet)

    get api_transactions_path
    assert_response :ok

    json_response = JSON.parse(response.body)
    yield_tx = json_response["transactions"].find { |t| t["type"] == "yield_claimed" }

    # 10_000 / 10^8 = 0.0001
    assert_equal 0.0001, yield_tx["amount"]
    assert_equal "wBTC", yield_tx["asset"]
  end

  test "GET /api/transactions uses contract underlying_asset for deposit and withdraw" do
    sign_in_as(@wallet)

    get api_transactions_path
    assert_response :ok

    json_response = JSON.parse(response.body)
    deposit = json_response["transactions"].find { |t| t["type"] == "deposit" }
    withdraw = json_response["transactions"].find { |t| t["type"] == "withdraw" }

    assert_equal @contract.underlying_asset, deposit["asset"]
    assert_equal @contract.underlying_asset, withdraw["asset"]
  end

  test "GET /api/transactions generates correct transaction id" do
    sign_in_as(@wallet)

    get api_transactions_path
    assert_response :ok

    json_response = JSON.parse(response.body)
    deposit = json_response["transactions"].find { |t| t["type"] == "deposit" }

    expected_id = "deposit-#{@deposit_event.transaction_hash}-#{@deposit_event.log_index}"
    assert_equal expected_id, deposit["id"]
  end

  # Pagination tests

  test "GET /api/transactions respects limit parameter" do
    sign_in_as(@wallet)

    get api_transactions_path, params: { limit: 2 }
    assert_response :ok

    json_response = JSON.parse(response.body)
    assert_equal 2, json_response["transactions"].length
    assert_equal 3, json_response["total_count"]
  end

  test "GET /api/transactions respects offset parameter" do
    sign_in_as(@wallet)

    get api_transactions_path, params: { offset: 1 }
    assert_response :ok

    json_response = JSON.parse(response.body)
    assert_equal 2, json_response["transactions"].length
    assert_equal 3, json_response["total_count"]
  end

  test "GET /api/transactions paginates correctly with limit and offset" do
    sign_in_as(@wallet)

    get api_transactions_path, params: { limit: 1, offset: 1 }
    assert_response :ok

    json_response = JSON.parse(response.body)
    assert_equal 1, json_response["transactions"].length
    assert_equal 3, json_response["total_count"]

    # Second most recent should be the Withdraw event (block 200)
    assert_equal "withdraw", json_response["transactions"][0]["type"]
  end

  test "GET /api/transactions defaults to limit of 4" do
    sign_in_as(@wallet)

    get api_transactions_path
    assert_response :ok

    json_response = JSON.parse(response.body)
    # With only 3 events, all fit within the default page size
    assert_equal 3, json_response["transactions"].length
  end

  test "GET /api/transactions caps limit at 15" do
    sign_in_as(@wallet)

    get api_transactions_path, params: { limit: 500 }
    assert_response :ok

    json_response = JSON.parse(response.body)
    assert_equal 3, json_response["transactions"].length
  end

  test "GET /api/transactions clamps negative limit to 1" do
    sign_in_as(@wallet)

    get api_transactions_path, params: { limit: -1 }
    assert_response :ok

    json_response = JSON.parse(response.body)
    assert_equal 1, json_response["transactions"].length
  end

  test "GET /api/transactions clamps negative offset to 0" do
    sign_in_as(@wallet)

    get api_transactions_path, params: { offset: -1 }
    assert_response :ok

    json_response = JSON.parse(response.body)
    assert_equal 3, json_response["transactions"].length
    assert_equal 3, json_response["total_count"]
  end

  test "GET /api/transactions clamps zero limit to 1" do
    sign_in_as(@wallet)

    get api_transactions_path, params: { limit: 0 }
    assert_response :ok

    json_response = JSON.parse(response.body)
    assert_equal 1, json_response["transactions"].length
  end

  # Filtering tests

  test "GET /api/transactions only returns events for the authenticated wallet" do
    other_wallet = wallets(:referrer)

    # Create event for a different wallet on the same contract
    ContractEvent.create!(
      event_name: ContractEvent::DEPOSIT,
      contract_address: @contract.address,
      caller_address: other_wallet.address,
      owner_address: other_wallet.address,
      transaction_hash: "0x#{SecureRandom.hex(32)}",
      block_hash: "0x#{SecureRandom.hex(32)}",
      block_number: 400,
      log_index: 0,
      block_timestamp: 30.minutes.ago,
      args: { "user" => other_wallet.address, "amount" => 2_000_000 }
    )

    sign_in_as(@wallet)

    get api_transactions_path
    assert_response :ok

    json_response = JSON.parse(response.body)
    assert_equal 3, json_response["total_count"]
    assert_equal 3, json_response["transactions"].length
  end

  test "GET /api/transactions only includes Deposit, Withdraw, and YieldClaimed events" do
    # Create a Harvest event for the same wallet (should not appear)
    ContractEvent.create!(
      event_name: ContractEvent::HARVEST,
      contract_address: @contract.address,
      caller_address: @wallet.address,
      owner_address: @wallet.address,
      transaction_hash: "0x#{SecureRandom.hex(32)}",
      block_hash: "0x#{SecureRandom.hex(32)}",
      block_number: 400,
      log_index: 0,
      block_timestamp: 30.minutes.ago,
      args: { "user" => @wallet.address, "amount" => 100 }
    )

    sign_in_as(@wallet)

    get api_transactions_path
    assert_response :ok

    json_response = JSON.parse(response.body)
    assert_equal 3, json_response["total_count"]

    types = json_response["transactions"].map { |t| t["type"] }
    assert_not_includes types, "harvest"
  end

  test "GET /api/transactions only includes events from vault contract addresses" do
    # Create a Deposit event on a non-vault address
    ContractEvent.create!(
      event_name: ContractEvent::DEPOSIT,
      contract_address: "0x#{SecureRandom.hex(20)}",
      caller_address: @wallet.address,
      owner_address: @wallet.address,
      transaction_hash: "0x#{SecureRandom.hex(32)}",
      block_hash: "0x#{SecureRandom.hex(32)}",
      block_number: 500,
      log_index: 0,
      block_timestamp: 10.minutes.ago,
      args: { "user" => @wallet.address, "amount" => 3_000_000 }
    )

    sign_in_as(@wallet)

    get api_transactions_path
    assert_response :ok

    json_response = JSON.parse(response.body)
    assert_equal 3, json_response["total_count"]
  end

  test "GET /api/transactions includes V2 deposit and withdraw using owner address" do
    # V2 events may have a router/relayer as caller, so the user is identified by args.owner.
    v2_tx_hash = "0x#{SecureRandom.hex(32)}"
    ContractEvent.create!(
      event_name: ContractEvent::V2_DEPOSIT,
      contract_address: @contract.address,
      caller_address: "0x9999999999999999999999999999999999999999",
      owner_address: @wallet.address,
      transaction_hash: v2_tx_hash,
      block_hash: "0x#{SecureRandom.hex(32)}",
      block_number: 800,
      log_index: 0,
      block_timestamp: 1.minute.ago,
      args: {
        "sender" => "0x9999999999999999999999999999999999999999",
        "owner" => @wallet.address,
        "assets" => 2_500_000
      }
    )

    ContractEvent.create!(
      event_name: ContractEvent::V2_WITHDRAW,
      contract_address: @contract.address,
      caller_address: "0x9999999999999999999999999999999999999999",
      owner_address: @wallet.address,
      transaction_hash: "0x#{SecureRandom.hex(32)}",
      block_hash: "0x#{SecureRandom.hex(32)}",
      block_number: 801,
      log_index: 0,
      block_timestamp: 30.seconds.ago,
      args: {
        "sender" => "0x9999999999999999999999999999999999999999",
        "receiver" => @wallet.address,
        "owner" => @wallet.address,
        "assets" => 1_250_000
      }
    )

    sign_in_as(@wallet)

    get api_transactions_path
    assert_response :ok

    json_response = JSON.parse(response.body)
    assert_equal 5, json_response["total_count"]

    v2_deposit = json_response["transactions"].find { |t| t["tx_hash"] == v2_tx_hash }
    assert_not_nil v2_deposit
    assert_equal "deposit", v2_deposit["type"]
    assert_equal 2.5, v2_deposit["amount"]
  end

  test "GET /api/transactions maps RewardsClaimed to yield_claimed and wBTC" do
    rewards_tx_hash = "0x#{SecureRandom.hex(32)}"
    ContractEvent.create!(
      event_name: ContractEvent::REWARDS_CLAIMED,
      contract_address: @contract.address,
      caller_address: "0x8888888888888888888888888888888888888888",
      owner_address: @wallet.address,
      transaction_hash: rewards_tx_hash,
      block_hash: "0x#{SecureRandom.hex(32)}",
      block_number: 900,
      log_index: 0,
      block_timestamp: 15.seconds.ago,
      args: { "user" => @wallet.address, "amount" => 25_000 }
    )

    sign_in_as(@wallet)

    get api_transactions_path
    assert_response :ok

    json_response = JSON.parse(response.body)
    reward_tx = json_response["transactions"].find { |t| t["tx_hash"] == rewards_tx_hash }

    assert_not_nil reward_tx
    assert_equal "yield_claimed", reward_tx["type"]
    assert_equal "wBTC", reward_tx["asset"]
    assert_equal 0.00025, reward_tx["amount"]
  end

  test "GET /api/transactions matches caller_address case-insensitively" do
    # Create a wallet with mixed-case address
    mixed_case_wallet = Wallet.create!(
      address: "0xAaBbCcDdEeFf1122334455667788990011223344"
    )

    # Create event with lowercase caller_address
    ContractEvent.create!(
      event_name: ContractEvent::DEPOSIT,
      contract_address: @contract.address,
      caller_address: "0xaabbccddeeff1122334455667788990011223344",
      owner_address: "0xaabbccddeeff1122334455667788990011223344",
      transaction_hash: "0x#{SecureRandom.hex(32)}",
      block_hash: "0x#{SecureRandom.hex(32)}",
      block_number: 600,
      log_index: 0,
      block_timestamp: 5.minutes.ago,
      args: { "amount" => 1_000_000 }
    )

    sign_in_as(mixed_case_wallet)

    get api_transactions_path
    assert_response :ok

    json_response = JSON.parse(response.body)
    assert_equal 1, json_response["total_count"]
  end

  # Empty state

  test "GET /api/transactions returns empty array when no transactions exist" do
    wallet_with_no_txs = wallets(:no_referral)
    sign_in_as(wallet_with_no_txs)

    get api_transactions_path
    assert_response :ok

    json_response = JSON.parse(response.body)
    assert_equal [], json_response["transactions"]
    assert_equal 0, json_response["total_count"]
  end

  # Input validation tests

  test "GET /api/transactions rejects non-numeric limit" do
    sign_in_as(@wallet)

    get api_transactions_path, params: { limit: "1 OR 1=1--" }
    assert_response :bad_request

    json_response = JSON.parse(response.body)
    assert_equal "limit and offset must be integers", json_response["error"]
  end

  test "GET /api/transactions rejects non-numeric offset" do
    sign_in_as(@wallet)

    get api_transactions_path, params: { offset: "0; DROP TABLE users--" }
    assert_response :bad_request
  end

  test "GET /api/transactions rejects alphabetic limit" do
    sign_in_as(@wallet)

    get api_transactions_path, params: { limit: "abc" }
    assert_response :bad_request
  end

  test "GET /api/transactions rejects limit with trailing garbage" do
    sign_in_as(@wallet)

    get api_transactions_path, params: { limit: "10abc" }
    assert_response :bad_request
  end

  test "GET /api/transactions accepts valid numeric strings" do
    sign_in_as(@wallet)

    get api_transactions_path, params: { limit: "5", offset: "0" }
    assert_response :ok
  end

  # Edge cases

  test "GET /api/transactions handles nil amount gracefully" do
    @deposit_event.update_columns(args: { "user" => @wallet.address, "amount" => nil })

    sign_in_as(@wallet)

    get api_transactions_path
    assert_response :ok

    json_response = JSON.parse(response.body)
    deposit = json_response["transactions"].find { |t| t["type"] == "deposit" }
    assert_equal 0.0, deposit["amount"]
  end

  test "GET /api/transactions handles nil block_timestamp" do
    @deposit_event.update_columns(block_timestamp: nil)

    sign_in_as(@wallet)

    get api_transactions_path
    assert_response :ok

    json_response = JSON.parse(response.body)
    deposit = json_response["transactions"].find { |t| t["type"] == "deposit" }
    assert_nil deposit["date"]
  end

  test "GET /api/transactions works with USDT contract" do
    usdt_contract = contracts(:usdt_contract)

    usdt_deposit = ContractEvent.create!(
      event_name: ContractEvent::DEPOSIT,
      contract_address: usdt_contract.address,
      caller_address: @wallet.address,
      owner_address: @wallet.address,
      transaction_hash: "0x#{SecureRandom.hex(32)}",
      block_hash: "0x#{SecureRandom.hex(32)}",
      block_number: 700,
      log_index: 0,
      block_timestamp: 1.minute.ago,
      args: { "user" => @wallet.address, "amount" => 2_000_000 }
    )

    sign_in_as(@wallet)

    get api_transactions_path
    assert_response :ok

    json_response = JSON.parse(response.body)
    assert_equal 4, json_response["total_count"]

    usdt_tx = json_response["transactions"].find { |t| t["tx_hash"] == usdt_deposit.transaction_hash }
    assert_equal "USDT", usdt_tx["asset"]
  end

  private

  def sign_in_as(wallet)
    get test_login_path(wallet_id: wallet.id)
    assert_response :ok
  end
end
