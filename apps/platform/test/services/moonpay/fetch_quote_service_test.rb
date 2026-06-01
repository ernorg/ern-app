# frozen_string_literal: true

require "test_helper"
require "webmock/minitest"

class Moonpay::FetchQuoteServiceTest < ActiveSupport::TestCase
  WALLET_ADDRESS = "0xd8dA6BF26964aF9D7eEd9e03E53415D37aA96045"

  COMMON_PARAMS = {
    trade_type: "buy",
    quote_currency_code: "usdc",
    base_currency_code: "eur",
    base_currency_amount: 100,
    payment_method: "card",
    wallet_address: WALLET_ADDRESS
  }.freeze

  setup do
    ENV["MOONPAY_PUBLISHABLE_API_KEY"] = "pk_test_key"
    ENV["MOONPAY_SECRET_KEY"] = "sk_test_secret"
  end

  test "provider id is moonpay" do
    assert_equal "moonpay", Moonpay::FetchQuoteService::PROVIDER_ID
  end

  test "returns failure when secret key is blank" do
    ENV["MOONPAY_SECRET_KEY"] = ""

    result = fetch_buy_quote

    assert result.failed?
    assert_equal "Provider is not configured", result.error
  end

  test "returns failure on non-200 API response" do
    stub_buy_quote_api(status: 400, body: "Bad Request")

    result = fetch_buy_quote

    assert result.failed?
  end

  test "returns normalized buy quote" do
    stub_buy_quote_api(body: buy_quote_payload.to_json)

    with_contract_for_asset(mock_contract) do
      result = fetch_buy_quote

      assert result.success?
      quote = result.quote
      assert_equal "moonpay", quote[:id]
      assert_equal "MoonPay", quote[:name]
      assert_equal 100.0, quote[:amount_in]
      assert_equal 97.5, quote[:amount_out]
      assert_equal "USDC", quote[:crypto][:symbol]
      assert_equal "EUR", quote[:fiat][:symbol]
      assert_equal "card", quote[:payment_method]
      assert_nil quote[:href]
    end
  end

  test "returns normalized sell quote" do
    stub_sell_quote_api(body: sell_quote_payload.to_json)

    with_contract_for_asset(mock_contract) do
      result = Moonpay::FetchQuoteService.call(
        trade_type: "sell", quote_currency_code: "eur",
        base_currency_code: "usdc", base_currency_amount: 50,
        payment_method: "sepa", wallet_address: WALLET_ADDRESS
      )

      assert result.success?
      assert_equal "moonpay", result.quote[:id]
      assert_nil result.quote[:href]
    end
  end

  test "returns failure on invalid JSON" do
    stub_buy_quote_api(body: "not json")

    result = fetch_buy_quote

    assert result.failed?
    assert_match(/Invalid JSON/, result.error)
  end

  test "serializes BigDecimal amount as plain number in API request" do
    stub_buy_quote_api(body: buy_quote_payload.to_json)

    with_contract_for_asset(mock_contract) do
      Moonpay::FetchQuoteService.call(
        **COMMON_PARAMS.merge(base_currency_amount: BigDecimal("100"))
      )
    end

    assert_requested(:get, /baseCurrencyAmount=100\.0/)
  end

  test "maps sepa to sepa_bank_transfer for API request" do
    stub_buy_quote_api(body: buy_quote_payload.to_json)

    with_contract_for_asset(mock_contract) do
      Moonpay::FetchQuoteService.call(
        **COMMON_PARAMS.merge(payment_method: "sepa")
      )
    end

    assert_requested(:get, /paymentMethod=sepa_bank_transfer/)
  end

  test "includes wallet address in receiver" do
    stub_buy_quote_api(body: buy_quote_payload.to_json)

    with_contract_for_asset(mock_contract) do
      result = fetch_buy_quote
      assert_equal WALLET_ADDRESS, result.quote[:receiver][:address]
    end
  end

  test "handles missing contract gracefully" do
    stub_buy_quote_api(body: buy_quote_payload.to_json)

    with_contract_for_asset(nil) do
      result = fetch_buy_quote

      assert result.success?
      assert_nil result.quote[:crypto][:address]
    end
  end

  private

  def fetch_buy_quote
    Moonpay::FetchQuoteService.call(**COMMON_PARAMS)
  end

  def buy_quote_payload
    {
      baseCurrencyAmount: 100.0,
      quoteCurrencyAmount: 97.5,
      quoteCurrencyPrice: 1.0,
      feeAmount: 2.5,
      networkFeeAmount: 0.5,
      baseCurrency: { code: "eur", name: "Euro" },
      quoteCurrency: { code: "usdc", name: "USD Coin" },
      paymentMethod: "credit_debit_card"
    }
  end

  def sell_quote_payload
    {
      baseCurrencyAmount: 50.0,
      quoteCurrencyAmount: 48.0,
      baseCurrencyPrice: 1.0,
      feeAmount: 1.5,
      networkFeeAmount: 0.3,
      baseCurrency: { code: "usdc", name: "USD Coin" },
      quoteCurrency: { code: "eur", name: "Euro" },
      quoteCurrencyCode: "eur",
      paymentMethod: "sepa_bank_transfer"
    }
  end

  def stub_buy_quote_api(status: 200, body: "")
    stub_request(:get, /api\.moonpay\.com\/v3\/currencies\/usdc\/buy_quote/)
      .to_return(status:, body:, headers: { "Content-Type" => "application/json" })
  end

  def stub_sell_quote_api(status: 200, body: "")
    stub_request(:get, /api\.moonpay\.com\/v3\/currencies\/usdc\/sell_quote/)
      .to_return(status:, body:, headers: { "Content-Type" => "application/json" })
  end

  def mock_contract
    @mock_contract ||= OpenStruct.new(
      underlying_asset: "USD Coin",
      underlying_address: "0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48",
      decimals: 6
    )
  end

  def with_contract_for_asset(contract)
    original = Contract.method(:for_asset)
    Contract.define_singleton_method(:for_asset) { |_| contract }
    yield
  ensure
    Contract.define_singleton_method(:for_asset, original)
  end
end
