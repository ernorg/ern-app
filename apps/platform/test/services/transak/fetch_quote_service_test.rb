# frozen_string_literal: true

require "test_helper"
require "webmock/minitest"

class Transak::FetchQuoteServiceTest < ActiveSupport::TestCase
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
    ENV["TRANSAK_API_KEY"] = "tk_test_key"
    ENV["TRANSAK_API_SECRET"] = "ts_test_secret"
    ENV["TRANSAK_REFERRER_DOMAIN"] = "app.example.com"
    ENV["TRANSAK_PARTNER_API_URL"] = "https://api-stg.transak.com"
    Rails.cache.delete("transak_access_token")
  end

  test "provider id is transak" do
    assert_equal "transak", Transak::FetchQuoteService::PROVIDER_ID
  end

  test "returns failure when API key is blank" do
    ENV["TRANSAK_API_KEY"] = ""

    result = fetch_buy_quote

    assert result.failed?
    assert_equal "Provider is not configured", result.error
  end

  test "returns failure when referrer domain is blank" do
    ENV["TRANSAK_REFERRER_DOMAIN"] = ""

    result = fetch_buy_quote

    assert result.failed?
    assert_equal "Provider is not configured", result.error
  end

  test "returns failure on non-200 quote API response" do
    stub_quote_api(status: 400, body: { error: { message: "Bad Request" } }.to_json)

    result = fetch_buy_quote

    assert result.failed?
    assert_match(/400/, result.error)
  end

  test "returns normalized buy quote" do
    stub_quote_api(body: buy_quote_payload.to_json)

    with_contract_for_asset(mock_contract) do
      result = fetch_buy_quote

      assert result.success?
      quote = result.quote
      assert_equal "transak", quote[:id]
      assert_equal "Transak", quote[:name]
      assert_equal 100.0, quote[:amount_in]
      assert_equal 98.5, quote[:amount_out]
      assert_equal "USDC", quote[:crypto][:symbol]
      assert_equal "EUR", quote[:fiat][:symbol]
      assert_equal "card", quote[:payment_method]
      assert_nil quote[:href]
    end
  end

  test "returns normalized sell quote" do
    stub_quote_api(body: sell_quote_payload.to_json, is_sell: true)

    with_contract_for_asset(mock_contract) do
      result = Transak::FetchQuoteService.call(
        trade_type: "sell", quote_currency_code: "eur",
        base_currency_code: "usdc", base_currency_amount: 50,
        payment_method: "sepa", wallet_address: WALLET_ADDRESS
      )

      assert result.success?
      assert_equal "transak", result.quote[:id]
      assert_nil result.quote[:href]
    end
  end

  test "returns failure on invalid JSON from quote API" do
    stub_quote_api(body: "not json")

    result = fetch_buy_quote

    assert result.failed?
    assert_match(/Invalid JSON/, result.error)
  end

  test "maps card payment method to credit_debit_card" do
    stub_quote_api(body: buy_quote_payload.to_json)

    with_contract_for_asset(mock_contract) do
      fetch_buy_quote
    end

    assert_requested(:get, /paymentMethod=credit_debit_card/)
  end

  test "maps sepa payment method to sepa_bank_transfer" do
    stub_quote_api(body: buy_quote_payload.to_json)

    with_contract_for_asset(mock_contract) do
      Transak::FetchQuoteService.call(**COMMON_PARAMS.merge(payment_method: "sepa"))
    end

    assert_requested(:get, /paymentMethod=sepa_bank_transfer/)
  end

  test "includes wallet address in receiver" do
    stub_quote_api(body: buy_quote_payload.to_json)

    with_contract_for_asset(mock_contract) do
      result = fetch_buy_quote
      assert_equal WALLET_ADDRESS, result.quote[:receiver][:address]
    end
  end

  test "handles missing contract gracefully" do
    stub_quote_api(body: buy_quote_payload.to_json)

    with_contract_for_asset(nil) do
      result = fetch_buy_quote

      assert result.success?
      assert_nil result.quote[:crypto][:address]
    end
  end

  test "returns failure on network error" do
    stub_request(:get, /transak\.com/).to_timeout

    result = fetch_buy_quote

    assert result.failed?
    assert_match(/Network error/, result.error)
  end

  test "passes isBuyOrSell=BUY for buy trade" do
    stub_quote_api(body: buy_quote_payload.to_json)

    with_contract_for_asset(mock_contract) do
      fetch_buy_quote
    end

    assert_requested(:get, /isBuyOrSell=BUY/)
  end

  test "passes isBuyOrSell=SELL for sell trade" do
    stub_quote_api(body: sell_quote_payload.to_json, is_sell: true)

    with_contract_for_asset(mock_contract) do
      Transak::FetchQuoteService.call(
        trade_type: "sell", quote_currency_code: "eur",
        base_currency_code: "usdc", base_currency_amount: 50,
        payment_method: "sepa", wallet_address: WALLET_ADDRESS
      )
    end

    assert_requested(:get, /isBuyOrSell=SELL/)
  end

  test "passes fiatAmount for buy trade quote" do
    stub_quote_api(body: buy_quote_payload.to_json)

    with_contract_for_asset(mock_contract) do
      fetch_buy_quote
    end

    assert_requested(:get, /fiatAmount=100/)
    assert_not_requested(:get, /cryptoAmount=/)
  end

  test "passes cryptoAmount for sell trade quote" do
    stub_quote_api(body: sell_quote_payload.to_json, is_sell: true)

    with_contract_for_asset(mock_contract) do
      Transak::FetchQuoteService.call(
        trade_type: "sell", quote_currency_code: "eur",
        base_currency_code: "usdc", base_currency_amount: 50,
        payment_method: "sepa", wallet_address: WALLET_ADDRESS
      )
    end

    assert_requested(:get, /cryptoAmount=50/)
    assert_not_requested(:get, /fiatAmount=/)
  end

  private

  def fetch_buy_quote
    Transak::FetchQuoteService.call(**COMMON_PARAMS)
  end

  def buy_quote_payload
    {
      response: {
        quoteId: "ea57d316-098a-4ead-8300-266a6d5bed5e",
        conversionPrice: 1.015,
        fiatCurrency: "EUR",
        cryptoCurrency: "USDC",
        paymentMethod: "credit_debit_card",
        fiatAmount: 100,
        cryptoAmount: 98.5,
        isBuyOrSell: "BUY",
        network: "arbitrum",
        totalFee: 1.5,
        feeDecimal: 0.015,
        feeBreakdown: [
          { name: "Transak fee", value: 1.5, id: "transak_fee" },
          { name: "Network/Exchange fee", value: 0, id: "network_fee" }
        ],
        nonce: 1747890325
      }
    }
  end

  def sell_quote_payload
    {
      response: {
        quoteId: "fa68e427-109b-5bfe-9411-377b7e6cef6f",
        conversionPrice: 0.98,
        fiatCurrency: "EUR",
        cryptoCurrency: "USDC",
        paymentMethod: "sepa_bank_transfer",
        fiatAmount: 49.0,
        cryptoAmount: 50,
        isBuyOrSell: "SELL",
        network: "arbitrum",
        totalFee: 1.0,
        feeDecimal: 0.02,
        feeBreakdown: [
          { name: "Transak fee", value: 1.0, id: "transak_fee" },
          { name: "Network/Exchange fee", value: 0, id: "network_fee" }
        ],
        nonce: 1747890400
      }
    }
  end

  def stub_quote_api(status: 200, body: "", is_sell: false)
    stub_request(:get, /transak\.com\/api\/v1\/pricing\/public\/quotes/)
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
