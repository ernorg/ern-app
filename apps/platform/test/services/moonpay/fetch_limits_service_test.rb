# frozen_string_literal: true

require "test_helper"
require "webmock/minitest"

class Moonpay::FetchLimitsServiceTest < ActiveSupport::TestCase
  setup do
    @original_moonpay_key = ENV["MOONPAY_PUBLISHABLE_API_KEY"]
    ENV["MOONPAY_PUBLISHABLE_API_KEY"] = "pk_test_key"
  end

  teardown do
    ENV["MOONPAY_PUBLISHABLE_API_KEY"] = @original_moonpay_key
  end

  test "returns limits from baseCurrency nested data" do
    payload = {
      baseCurrency: {
        minBuyAmount: 20.0,
        maxBuyAmount: 10_000.0,
        minSellAmount: 10.0,
        maxSellAmount: 5_000.0
      }
    }
    stub_limits_api(body: payload.to_json)

    result = Moonpay::FetchLimitsService.call(currency_code: "usdc", base_currency_code: "eur", payment_method: "card")

    assert result.success?
    assert_equal 20.0, result.min_buy_amount
    assert_equal 10_000.0, result.max_buy_amount
    assert_equal 10.0, result.min_sell_amount
    assert_equal 5_000.0, result.max_sell_amount
  end

  test "falls back to top-level limits when baseCurrency is missing" do
    payload = { minBuyAmount: 25.0, maxBuyAmount: 8_000.0, minSellAmount: 15.0, maxSellAmount: 4_000.0 }
    stub_limits_api(body: payload.to_json)

    result = Moonpay::FetchLimitsService.call(currency_code: "usdt", base_currency_code: "usd", payment_method: "sepa")

    assert result.success?
    assert_equal 25.0, result.min_buy_amount
    assert_equal 8_000.0, result.max_buy_amount
  end

  test "maps sepa payment method to sepa_bank_transfer" do
    stub_limits_api(body: valid_payload.to_json)

    Moonpay::FetchLimitsService.call(currency_code: "usdc", base_currency_code: "eur", payment_method: "sepa")

    assert_requested(:get, /paymentMethod=sepa_bank_transfer/)
  end

  test "maps card payment method to credit_debit_card" do
    stub_limits_api(body: valid_payload.to_json)

    Moonpay::FetchLimitsService.call(currency_code: "usdc", base_currency_code: "eur", payment_method: "card")

    assert_requested(:get, /paymentMethod=credit_debit_card/)
  end

  test "returns nil for non-numeric limit fields" do
    payload = { minBuyAmount: "abc", maxBuyAmount: 10_000, minSellAmount: 10, maxSellAmount: 5_000 }
    stub_limits_api(body: payload.to_json)

    result = Moonpay::FetchLimitsService.call(currency_code: "usdc", base_currency_code: "eur", payment_method: "card")

    assert result.success?
    assert_nil result.min_buy_amount
    assert_equal 10_000.0, result.max_buy_amount
  end

  test "fails on non-200 API response" do
    stub_limits_api(status: 500, body: "Server Error")

    result = Moonpay::FetchLimitsService.call(currency_code: "usdc", base_currency_code: "eur", payment_method: "card")

    assert result.failed?
    assert_match(/returned 500/, result.error)
  end

  test "fails on invalid JSON" do
    stub_limits_api(body: "not json")

    result = Moonpay::FetchLimitsService.call(currency_code: "usdc", base_currency_code: "eur", payment_method: "card")

    assert result.failed?
    assert_equal "Invalid response from MoonPay", result.error
  end

  test "fails on network error" do
    stub_request(:get, /api\.moonpay\.com\/v3\/currencies\/usdc\/limits/).to_timeout

    result = Moonpay::FetchLimitsService.call(currency_code: "usdc", base_currency_code: "eur", payment_method: "card")

    assert result.failed?
    assert_equal "Failed to fetch limits", result.error
  end

  test "fails for unsupported payment method" do
    result = Moonpay::FetchLimitsService.call(currency_code: "usdc", base_currency_code: "eur", payment_method: "apple_pay")

    assert result.failed?
    assert_equal "Unsupported payment method: apple_pay", result.error
  end

  test "fails when API key is blank" do
    ENV["MOONPAY_PUBLISHABLE_API_KEY"] = ""

    result = Moonpay::FetchLimitsService.call(currency_code: "usdc", base_currency_code: "eur", payment_method: "card")

    assert result.failed?
    assert_equal "Provider is not configured", result.error
  end

  private

  def valid_payload
    { minBuyAmount: 20, maxBuyAmount: 10_000, minSellAmount: 10, maxSellAmount: 5_000 }
  end

  def stub_limits_api(status: 200, body: "")
    stub_request(:get, /api\.moonpay\.com\/v3\/currencies\/\w+\/limits/)
      .to_return(status:, body:, headers: { "Content-Type" => "application/json" })
  end
end
