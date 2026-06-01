# frozen_string_literal: true

require "test_helper"
require "webmock/minitest"

class Transak::FetchLimitsServiceTest < ActiveSupport::TestCase
  setup do
    ENV["TRANSAK_API_KEY"] = "tk_test_key"
    ENV["TRANSAK_PARTNER_API_URL"] = "https://api-stg.transak.com"
  end

  test "returns failure when API key is blank" do
    ENV["TRANSAK_API_KEY"] = ""

    result = Transak::FetchLimitsService.call(currency_code: "eur", base_currency_code: "eur", payment_method: "card")

    assert result.failed?
    assert_equal "Provider is not configured", result.error
  end

  test "returns min and max amounts for matching currency and payment method" do
    stub_fiat_currencies_api(body: fiat_currencies_payload.to_json)

    result = Transak::FetchLimitsService.call(currency_code: "usdc", base_currency_code: "eur", payment_method: "card")

    assert result.success?
    assert_equal 30.0, result.min_buy_amount
    assert_equal 5000.0, result.max_buy_amount
  end

  test "returns failure when fiat currency is not found" do
    stub_fiat_currencies_api(body: fiat_currencies_payload.to_json)

    result = Transak::FetchLimitsService.call(currency_code: "usdc", base_currency_code: "xxx", payment_method: "card")

    assert result.failed?
    assert_match(/not found/i, result.error)
  end

  test "returns failure on non-200 response" do
    stub_fiat_currencies_api(status: 500, body: "Internal Server Error")

    result = Transak::FetchLimitsService.call(currency_code: "usdc", base_currency_code: "eur", payment_method: "card")

    assert result.failed?
    assert_match(/500/, result.error)
  end

  test "returns failure on invalid JSON" do
    stub_fiat_currencies_api(body: "not json")

    result = Transak::FetchLimitsService.call(currency_code: "usdc", base_currency_code: "eur", payment_method: "card")

    assert result.failed?
    assert_match(/Invalid JSON/, result.error)
  end

  test "returns failure on network error" do
    stub_request(:get, /api-stg\.transak\.com/).to_timeout

    result = Transak::FetchLimitsService.call(currency_code: "usdc", base_currency_code: "eur", payment_method: "card")

    assert result.failed?
    assert_match(/Network error/, result.error)
  end

  test "returns failure for unsupported payment method" do
    stub_fiat_currencies_api(body: fiat_currencies_payload.to_json)

    result = Transak::FetchLimitsService.call(currency_code: "usdc", base_currency_code: "eur", payment_method: "wire")

    assert result.failed?
    assert_match(/Unsupported payment method/, result.error)
  end

  private

  def fiat_currencies_payload
    {
      response: [
        {
          symbol: "EUR",
          supportedCountries: ["DE", "FR", "PT"],
          paymentOptions: [
            {
              id: "credit_debit_card",
              name: "Credit/Debit Card",
              minAmount: 30,
              maxAmount: 5000
            },
            {
              id: "sepa_bank_transfer",
              name: "SEPA Transfer",
              minAmount: 50,
              maxAmount: 15000
            }
          ]
        },
        {
          symbol: "GBP",
          supportedCountries: ["GB"],
          paymentOptions: [
            {
              id: "gbp_bank_transfer",
              name: "Bank Transfer",
              minAmount: 20,
              maxAmount: 10000
            }
          ]
        }
      ]
    }
  end

  def stub_fiat_currencies_api(status: 200, body: "")
    stub_request(:get, /api-stg\.transak\.com.*fiat-currencies/)
      .to_return(status:, body:, headers: { "Content-Type" => "application/json" })
  end
end
