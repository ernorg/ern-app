# frozen_string_literal: true

require "test_helper"
require "webmock/minitest"

class Quotes::FetchQuotesServiceTest < ActiveSupport::TestCase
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
    ENV["TRANSAK_API_KEY"] = ""
    ENV["TRANSAK_REFERRER_DOMAIN"] = ""
    ENV["TRANSAK_PARTNER_API_URL"] = "https://api-stg.transak.com"
  end

  test "returns providers when moonpay quote succeeds" do
    payload = buy_quote_payload
    stub_buy_quote_api(body: payload.to_json)
    with_contract_for_asset do
      result = Quotes::FetchQuotesService.call(**COMMON_PARAMS)

      assert result.success?
      assert_equal 1, result.providers.length
      assert_equal "moonpay", result.providers.first[:id]
    end
  end

  test "returns providers from both moonpay and transak" do
    ENV["TRANSAK_API_KEY"] = "tk_test_key"
    ENV["TRANSAK_REFERRER_DOMAIN"] = "app.example.com"
    stub_buy_quote_api(body: buy_quote_payload.to_json)
    stub_transak_quote_api(body: transak_quote_payload.to_json)

    with_contract_for_asset do
      result = Quotes::FetchQuotesService.call(**COMMON_PARAMS)

      assert result.success?
      assert_equal 2, result.providers.length
      ids = result.providers.map { |p| p[:id] }
      assert_includes ids, "moonpay"
      assert_includes ids, "transak"
    end
  end

  test "returns failure when all providers fail" do
    ENV["MOONPAY_SECRET_KEY"] = ""

    result = Quotes::FetchQuotesService.call(**COMMON_PARAMS)

    assert result.failed?
    assert_includes result.error, "Moonpay::FetchQuoteService"
    assert_includes result.error, "Transak::FetchQuoteService"
  end

  test "succeeds with partial provider failure" do
    stub_buy_quote_api(status: 500, body: "Server Error")

    ENV["TRANSAK_API_KEY"] = "tk_test_key"
    ENV["TRANSAK_REFERRER_DOMAIN"] = "app.example.com"
    stub_transak_quote_api(body: transak_quote_payload.to_json)

    with_contract_for_asset do
      result = Quotes::FetchQuotesService.call(**COMMON_PARAMS)

      assert result.success?
      assert_equal 1, result.providers.length
      assert_equal "transak", result.providers.first[:id]
    end
  end

  private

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

  def stub_buy_quote_api(status: 200, body: "")
    stub_request(:get, /api\.moonpay\.com\/v3\/currencies\/usdc\/buy_quote/)
      .to_return(status:, body:, headers: { "Content-Type" => "application/json" })
  end

  def stub_transak_quote_api(status: 200, body: "")
    stub_request(:get, /api-stg\.transak\.com\/api\/v1\/pricing\/public\/quotes/)
      .to_return(status:, body:, headers: { "Content-Type" => "application/json" })
  end

  def transak_quote_payload
    {
      response: {
        fiatCurrency: "EUR",
        cryptoCurrency: "USDC",
        paymentMethod: "credit_debit_card",
        fiatAmount: 100,
        cryptoAmount: 98.5,
        feeBreakdown: [
          { name: "Transak fee", value: 1.5, id: "transak_fee" },
          { name: "Network/Exchange fee", value: 0, id: "network_fee" }
        ]
      }
    }
  end

  def with_contract_for_asset
    mock = OpenStruct.new(
      underlying_asset: "USD Coin",
      underlying_address: "0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48",
      decimals: 6
    )
    original = Contract.method(:for_asset)
    Contract.define_singleton_method(:for_asset) { |_| mock }
    yield
  ensure
    Contract.define_singleton_method(:for_asset, original)
  end
end
