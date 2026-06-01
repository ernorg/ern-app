# frozen_string_literal: true

require "test_helper"
require "webmock/minitest"

class Transak::VerifyTransactionServiceTest < ActiveSupport::TestCase
  ORDER_ID = "322dc79c-fad2-4df1-bf50-b292191fc953"

  setup do
    ENV["TRANSAK_API_KEY"] = "tk_test_key"
    ENV["TRANSAK_API_SECRET"] = "ts_test_secret"
    ENV["TRANSAK_PARTNER_API_URL"] = "https://api-stg.transak.com"
    Rails.cache.delete("transak_access_token")
  end

  test "returns failure when transaction ID is blank" do
    result = Transak::VerifyTransactionService.call(transaction_id: "")

    assert result.failed?
    assert_equal "Transaction ID is required", result.error
  end

  test "returns failure when transaction ID is not a valid UUID" do
    result = Transak::VerifyTransactionService.call(transaction_id: "not-a-uuid")

    assert result.failed?
    assert_equal "Transaction ID is not a valid UUID", result.error
  end

  test "returns order details on success" do
    stub_access_token
    stub_order_api(body: order_payload.to_json)

    result = Transak::VerifyTransactionService.call(transaction_id: ORDER_ID)

    assert result.success?
    assert_equal ORDER_ID, result.transaction_id
    assert_equal "COMPLETED", result.status
    assert_equal "usdc", result.base_currency_code
    assert_equal "50", result.base_currency_amount
    assert_nil result.deposit_wallet_address
    assert_nil result.deposit_wallet_address_tag
  end

  test "returns failure when access token fetch fails" do
    stub_access_token_failure

    result = Transak::VerifyTransactionService.call(transaction_id: ORDER_ID)

    assert result.failed?
    assert_match(/access token/i, result.error)
  end

  test "returns failure on non-200 order API response" do
    stub_access_token
    stub_order_api(status: 404, body: { error: { message: "Not Found" } }.to_json)

    result = Transak::VerifyTransactionService.call(transaction_id: ORDER_ID)

    assert result.failed?
    assert_match(/not found|404/i, result.error)
  end

  test "returns failure on invalid JSON" do
    stub_access_token
    stub_order_api(body: "not json")

    result = Transak::VerifyTransactionService.call(transaction_id: ORDER_ID)

    assert result.failed?
    assert_match(/Invalid JSON/, result.error)
  end

  test "returns failure on network error" do
    stub_access_token
    stub_request(:get, /api-stg\.transak\.com\/partners\/api\/v2\/order/).to_timeout

    result = Transak::VerifyTransactionService.call(transaction_id: ORDER_ID)

    assert result.failed?
    assert_match(/Network error/, result.error)
  end

  test "sends access token in header" do
    stub_access_token
    stub_order_api(body: order_payload.to_json)

    Transak::VerifyTransactionService.call(transaction_id: ORDER_ID)

    assert_requested(:get, /api-stg\.transak\.com\/partners\/api\/v2\/order\/#{ORDER_ID}/) { |req|
      req.headers["Access-Token"] == "eyJ_access_token"
    }
  end

  private

  def order_payload
    {
      data: {
        _id: ORDER_ID,
        status: "COMPLETED",
        fiatCurrency: "EUR",
        cryptoCurrency: "USDC",
        isBuyOrSell: "SELL",
        fiatAmount: 49,
        cryptoAmount: 50,
        walletAddress: "0xd8dA6BF26964aF9D7eEd9e03E53415D37aA96045",
        transactionHash: "0xabc123",
        network: "arbitrum"
      }
    }
  end

  def stub_access_token
    stub_request(:post, /api-stg\.transak\.com\/partners\/api\/v2\/refresh-token/)
      .to_return(
        status: 200,
        body: { data: { accessToken: "eyJ_access_token", expiresAt: (Time.now + 7.days).to_i } }.to_json,
        headers: { "Content-Type" => "application/json" }
      )
  end

  def stub_access_token_failure
    stub_request(:post, /api-stg\.transak\.com\/partners\/api\/v2\/refresh-token/)
      .to_return(status: 401, body: { error: { message: "Unauthorized" } }.to_json, headers: { "Content-Type" => "application/json" })
  end

  def stub_order_api(status: 200, body: "")
    stub_request(:get, /api-stg\.transak\.com\/partners\/api\/v2\/order\/#{ORDER_ID}/)
      .to_return(status:, body:, headers: { "Content-Type" => "application/json" })
  end
end
