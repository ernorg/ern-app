# frozen_string_literal: true

require "test_helper"
require "webmock/minitest"

class Transak::FetchPaymentMethodsServiceTest < ActiveSupport::TestCase
  setup do
    ENV["TRANSAK_API_KEY"] = "tk_test_key"
    ENV["TRANSAK_PARTNER_API_URL"] = "https://api-stg.transak.com"
  end

  test "returns failure when API key is blank" do
    ENV["TRANSAK_API_KEY"] = ""

    result = Transak::FetchPaymentMethodsService.call(country_code: "PT", currency_code: "eur")

    assert result.failed?
    assert_equal "Provider is not configured", result.error
  end

  test "returns normalized payment methods for matching currency" do
    stub_fiat_currencies_api(body: fiat_currencies_payload.to_json)

    result = Transak::FetchPaymentMethodsService.call(country_code: "PT", currency_code: "eur")

    assert result.success?
    methods = result.payment_methods
    assert_equal 2, methods.length

    card_method = methods.find { |m| m[:id] == "card" }
    assert_not_nil card_method
    assert_equal "Credit/Debit Card", card_method[:name]

    sepa_method = methods.find { |m| m[:id] == "sepa" }
    assert_not_nil sepa_method
    assert_equal "SEPA Transfer", sepa_method[:name]
  end

  test "returns failure when currency is not found" do
    stub_fiat_currencies_api(body: fiat_currencies_payload.to_json)

    result = Transak::FetchPaymentMethodsService.call(country_code: "PT", currency_code: "xxx")

    assert result.failed?
    assert_match(/not found/i, result.error)
  end

  test "returns failure on non-200 response" do
    stub_fiat_currencies_api(status: 500, body: "Internal Server Error")

    result = Transak::FetchPaymentMethodsService.call(country_code: "PT", currency_code: "eur")

    assert result.failed?
    assert_match(/500/, result.error)
  end

  test "returns failure on invalid JSON" do
    stub_fiat_currencies_api(body: "not json")

    result = Transak::FetchPaymentMethodsService.call(country_code: "PT", currency_code: "eur")

    assert result.failed?
    assert_match(/Invalid JSON/, result.error)
  end

  test "returns failure on network error" do
    stub_request(:get, /transak\.com/).to_timeout

    result = Transak::FetchPaymentMethodsService.call(country_code: "PT", currency_code: "eur")

    assert result.failed?
    assert_match(/Network error/, result.error)
  end

  test "filters out unsupported payment methods" do
    payload = {
      response: [
        {
          symbol: "EUR",
          paymentOptions: [
            { id: "credit_debit_card", name: "Card", minAmount: 30, maxAmount: 5000 },
            { id: "unknown_method", name: "Unknown", minAmount: 10, maxAmount: 1000 }
          ]
        }
      ]
    }
    stub_fiat_currencies_api(body: payload.to_json)

    result = Transak::FetchPaymentMethodsService.call(country_code: "PT", currency_code: "eur")

    assert result.success?
    assert_equal 1, result.payment_methods.length
    assert_equal "card", result.payment_methods.first[:id]
  end

  private

  def fiat_currencies_payload
    {
      response: [
        {
          symbol: "EUR",
          paymentOptions: [
            { id: "credit_debit_card", name: "Credit/Debit Card", minAmount: 30, maxAmount: 5000 },
            { id: "sepa_bank_transfer", name: "SEPA Transfer", minAmount: 50, maxAmount: 15000 }
          ]
        },
        {
          symbol: "GBP",
          paymentOptions: [
            { id: "gbp_bank_transfer", name: "Bank Transfer", minAmount: 20, maxAmount: 10000 }
          ]
        }
      ]
    }
  end

  def stub_fiat_currencies_api(status: 200, body: "")
    stub_request(:get, /transak\.com.*fiat-currencies/)
      .to_return(status:, body:, headers: { "Content-Type" => "application/json" })
  end
end
