# frozen_string_literal: true

require "test_helper"
require "webmock/minitest"

class Moonpay::VerifyTransactionServiceTest < ActiveSupport::TestCase
  TRANSACTION_ID = "d4f7a1b2-3c4d-5e6f-7a8b-9c0d1e2f3a4b"

  setup do
    ENV["MOONPAY_SECRET_KEY"] = "sk_test_key"
  end

  test "returns deposit details on success" do
    stub_sell_tx_api(body: valid_payload.to_json)

    result = Moonpay::VerifyTransactionService.call(transaction_id: TRANSACTION_ID)

    assert result.success?
    assert_equal TRANSACTION_ID, result.transaction_id
    assert_equal "waitingForDeposit", result.status
    assert_equal "usdc", result.base_currency_code
    assert_equal "100.5", result.base_currency_amount
    assert_equal "0xMoonPayDepositWallet", result.deposit_wallet_address
    assert_nil result.deposit_wallet_address_tag
  end

  test "returns deposit wallet address tag when present" do
    payload = valid_payload
    payload["depositWallet"]["walletAddressTag"] = "memo-123"
    stub_sell_tx_api(body: payload.to_json)

    result = Moonpay::VerifyTransactionService.call(transaction_id: TRANSACTION_ID)

    assert result.success?
    assert_equal "memo-123", result.deposit_wallet_address_tag
  end

  test "fails when secret key is blank" do
    ENV["MOONPAY_SECRET_KEY"] = ""

    result = Moonpay::VerifyTransactionService.call(transaction_id: TRANSACTION_ID)

    assert result.failed?
    assert_equal "Provider is not configured", result.error
  end

  test "fails when transaction ID is blank" do
    result = Moonpay::VerifyTransactionService.call(transaction_id: "")

    assert result.failed?
    assert_equal "Transaction ID is required", result.error
  end

  test "fails when transaction ID is not a valid UUID" do
    result = Moonpay::VerifyTransactionService.call(transaction_id: "../other_endpoint")

    assert result.failed?
    assert_equal "Transaction ID is not a valid UUID", result.error
  end

  test "fails on non-200 API response" do
    stub_sell_tx_api(status: 404, body: "Not Found")

    result = Moonpay::VerifyTransactionService.call(transaction_id: TRANSACTION_ID)

    assert result.failed?
    assert_equal "Transaction not found or not accessible", result.error
  end

  test "fails when deposit wallet is missing from response" do
    payload = valid_payload
    payload.delete("depositWallet")
    stub_sell_tx_api(body: payload.to_json)

    result = Moonpay::VerifyTransactionService.call(transaction_id: TRANSACTION_ID)

    assert result.failed?
    assert_equal "No deposit wallet found for this transaction", result.error
  end

  test "fails when deposit wallet address is blank" do
    payload = valid_payload
    payload["depositWallet"]["walletAddress"] = ""
    stub_sell_tx_api(body: payload.to_json)

    result = Moonpay::VerifyTransactionService.call(transaction_id: TRANSACTION_ID)

    assert result.failed?
    assert_equal "No deposit wallet found for this transaction", result.error
  end

  test "fails on invalid JSON" do
    stub_sell_tx_api(body: "not json")

    result = Moonpay::VerifyTransactionService.call(transaction_id: TRANSACTION_ID)

    assert result.failed?
    assert_equal "Invalid response from MoonPay", result.error
  end

  test "fails on network error" do
    stub_request(:get, /api\.moonpay\.com\/v3\/sell_transactions/).to_timeout

    result = Moonpay::VerifyTransactionService.call(transaction_id: TRANSACTION_ID)

    assert result.failed?
    assert_equal "Failed to verify transaction", result.error
  end

  test "sends Authorization header with secret key" do
    stub = stub_sell_tx_api(body: valid_payload.to_json)

    Moonpay::VerifyTransactionService.call(transaction_id: TRANSACTION_ID)

    assert_requested stub, headers: { "Authorization" => "Api-Key sk_test_key" }
  end

  private

  def valid_payload
    {
      "id" => TRANSACTION_ID,
      "status" => "waitingForDeposit",
      "baseCurrencyAmount" => "100.5",
      "baseCurrency" => { "code" => "usdc" },
      "depositWallet" => {
        "walletAddress" => "0xMoonPayDepositWallet",
        "walletAddressTag" => nil
      }
    }
  end

  def stub_sell_tx_api(status: 200, body: "")
    stub_request(:get, "https://api.moonpay.com/v3/sell_transactions/#{TRANSACTION_ID}")
      .to_return(status:, body:, headers: { "Content-Type" => "application/json" })
  end
end
