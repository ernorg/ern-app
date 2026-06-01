# frozen_string_literal: true

require "test_helper"
require "webmock/minitest"

class Moonpay::FetchPaymentMethodsServiceTest < ActiveSupport::TestCase
  setup do
    ENV["MOONPAY_PUBLISHABLE_API_KEY"] = "pk_test_key"
  end

  test "returns normalized payment methods from API" do
    payload = [
      { paymentMethod: "credit_debit_card", name: "Visa / Mastercard", estimatedTime: "~5 min" },
      { paymentMethod: "sepa_bank_transfer", name: "SEPA", estimatedTime: "1-2 days" }
    ]
    stub_payment_methods_api(body: payload.to_json)

    result = Moonpay::FetchPaymentMethodsService.call(country_code: "PT", currency_code: "eur")

    assert result.success?
    assert_equal 2, result.payment_methods.length
    assert_equal "card", result.payment_methods[0][:id]
    assert_equal "sepa", result.payment_methods[1][:id]
  end

  test "deduplicates payment methods with same normalized id" do
    payload = [
      { paymentMethod: "credit_debit_card", name: "Card", estimatedTime: "~5 min" },
      { paymentMethod: "apple_pay", name: "Apple Pay", estimatedTime: "~5 min" },
      { paymentMethod: "google_pay", name: "Google Pay", estimatedTime: "~5 min" }
    ]
    stub_payment_methods_api(body: payload.to_json)

    result = Moonpay::FetchPaymentMethodsService.call(country_code: "PT", currency_code: "eur")

    assert result.success?
    card_methods = result.payment_methods.select { |m| m[:id] == "card" }
    assert_equal 1, card_methods.length
  end

  test "falls back when API returns non-200" do
    stub_payment_methods_api(status: 500, body: "Error")

    result = Moonpay::FetchPaymentMethodsService.call(country_code: "PT", currency_code: "eur")

    assert result.success?
    assert_equal Moonpay::FetchPaymentMethodsService::FALLBACK_METHODS, result.payment_methods
  end

  test "falls back on empty methods from API" do
    stub_payment_methods_api(body: [].to_json)

    result = Moonpay::FetchPaymentMethodsService.call(country_code: "PT", currency_code: "eur")

    assert result.success?
    assert_equal Moonpay::FetchPaymentMethodsService::FALLBACK_METHODS, result.payment_methods
  end

  test "falls back on invalid JSON" do
    stub_payment_methods_api(body: "not json")

    result = Moonpay::FetchPaymentMethodsService.call(country_code: "PT", currency_code: "eur")

    assert result.success?
    assert_equal Moonpay::FetchPaymentMethodsService::FALLBACK_METHODS, result.payment_methods
  end

  test "falls back on network error" do
    stub_request(:get, /api\.moonpay\.com\/v4\/payment_method\/config/).to_timeout

    result = Moonpay::FetchPaymentMethodsService.call(country_code: "PT", currency_code: "eur")

    assert result.success?
    assert_equal Moonpay::FetchPaymentMethodsService::FALLBACK_METHODS, result.payment_methods
  end

  test "handles paymentMethods nested object format" do
    payload = {
      paymentMethods: [
        { paymentMethod: "credit_debit_card", name: "Card", estimatedTime: "~5 min" }
      ]
    }
    stub_payment_methods_api(body: payload.to_json)

    result = Moonpay::FetchPaymentMethodsService.call(country_code: "US", currency_code: "usd")

    assert result.success?
    assert_equal 1, result.payment_methods.length
    assert_equal "card", result.payment_methods[0][:id]
  end

  test "uses type field when paymentMethod field is missing" do
    payload = [
      { type: "sepa_bank_transfer", name: "SEPA", estimatedTime: "1-2 days" }
    ]
    stub_payment_methods_api(body: payload.to_json)

    result = Moonpay::FetchPaymentMethodsService.call(country_code: "DE", currency_code: "eur")

    assert result.success?
    assert_equal "sepa", result.payment_methods[0][:id]
  end

  test "provides estimated time fallback" do
    payload = [{ paymentMethod: "sepa_bank_transfer" }]
    stub_payment_methods_api(body: payload.to_json)

    result = Moonpay::FetchPaymentMethodsService.call(country_code: "PT", currency_code: "eur")

    assert result.success?
    assert_equal "1-2 business days", result.payment_methods[0][:estimated_time]
  end

  test "uppercases country code" do
    stub_payment_methods_api(body: [].to_json)

    Moonpay::FetchPaymentMethodsService.call(country_code: "pt", currency_code: "eur")

    assert_requested(:get, /countryCode=PT/)
  end

  private

  def stub_payment_methods_api(status: 200, body: "")
    stub_request(:get, /api\.moonpay\.com\/v4\/payment_method\/config/)
      .to_return(status:, body:, headers: { "Content-Type" => "application/json" })
  end
end
