# frozen_string_literal: true

require "test_helper"

class Api::RampsControllerTest < ActionDispatch::IntegrationTest
  VALID_WALLET = "0xd8dA6BF26964aF9D7eEd9e03E53415D37aA96045"

  setup do
    config = Config.find_or_create_by!(name: "ramp_swaps_enabled") { |c| c.value = "true" }
    config.update!(value: "true")
    @wallet = wallets(:user)
    sign_in_as(@wallet)
  end

  # ── authentication ───────────────────────────────────────────────────

  test "POST /api/ramps/quotes returns unauthorized without wallet" do
    reset!
    post "/api/ramps/quotes", params: { tradeType: "buy", baseCurrencyAmount: 100, quoteCurrencyCode: "usdc", baseCurrencyCode: "eur", paymentMethod: "card" }
    assert_response :unauthorized
  end

  # ── quotes ──────────────────────────────────────────────────────────

  test "POST /api/ramps/quotes rejects missing trade type" do
    post "/api/ramps/quotes", params: { baseCurrencyAmount: 100, quoteCurrencyCode: "usdc", baseCurrencyCode: "eur", paymentMethod: "card" }
    assert_response :unprocessable_entity
    assert_equal "Invalid trade type", json_body["error"]
  end

  test "POST /api/ramps/quotes rejects invalid trade type" do
    post "/api/ramps/quotes", params: { tradeType: "swap", baseCurrencyAmount: 100, quoteCurrencyCode: "usdc", baseCurrencyCode: "eur", paymentMethod: "card" }
    assert_response :unprocessable_entity
    assert_equal "Invalid trade type", json_body["error"]
  end

  test "POST /api/ramps/quotes rejects invalid payment method" do
    post "/api/ramps/quotes", params: { tradeType: "buy", baseCurrencyAmount: 100, quoteCurrencyCode: "usdc", baseCurrencyCode: "eur", paymentMethod: "wire" }
    assert_response :unprocessable_entity
    assert_equal "Invalid payment method", json_body["error"]
  end

  test "POST /api/ramps/quotes rejects zero amount" do
    post "/api/ramps/quotes", params: { tradeType: "buy", baseCurrencyAmount: 0, quoteCurrencyCode: "usdc", baseCurrencyCode: "eur", paymentMethod: "card" }
    assert_response :unprocessable_entity
    assert_equal "Invalid amount", json_body["error"]
  end

  test "POST /api/ramps/quotes rejects negative amount" do
    post "/api/ramps/quotes", params: { tradeType: "buy", baseCurrencyAmount: -50, quoteCurrencyCode: "usdc", baseCurrencyCode: "eur", paymentMethod: "card" }
    assert_response :unprocessable_entity
    assert_equal "Invalid amount", json_body["error"]
  end

  test "POST /api/ramps/quotes rejects invalid crypto currency" do
    post "/api/ramps/quotes", params: { tradeType: "buy", baseCurrencyAmount: 100, quoteCurrencyCode: "doge", baseCurrencyCode: "eur", paymentMethod: "card" }
    assert_response :unprocessable_entity
    assert_equal "Invalid crypto currency", json_body["error"]
  end

  test "POST /api/ramps/quotes returns providers on success" do
    mock_providers = [{ id: "moonpay", name: "MoonPay", amount_out: 99.5 }]
    result = ServiceBase::Result.new(success: true, providers: mock_providers)

    Quotes::FetchQuotesService.stub_any_instance(:call, result) do
      post "/api/ramps/quotes", params: {
        tradeType: "buy", baseCurrencyAmount: 100,
        quoteCurrencyCode: "usdc", baseCurrencyCode: "eur", paymentMethod: "card"
      }
    end

    assert_response :ok
    providers = json_body["providers"]
    assert_equal 1, providers.length
    assert_equal "moonpay", providers.first["id"]
  end

  test "POST /api/ramps/quotes returns empty providers on failure" do
    result = ServiceBase::Result.new(success: false, error: "No providers")

    Quotes::FetchQuotesService.stub_any_instance(:call, result) do
      post "/api/ramps/quotes", params: {
        tradeType: "buy", baseCurrencyAmount: 100,
        quoteCurrencyCode: "usdc", baseCurrencyCode: "eur", paymentMethod: "card"
      }
    end

    assert_response :ok
    assert_equal [], json_body["providers"]
  end

  test "POST /api/ramps/quotes accepts sell trade type with valid params" do
    mock_providers = [{ id: "moonpay", name: "MoonPay" }]
    result = ServiceBase::Result.new(success: true, providers: mock_providers)

    Quotes::FetchQuotesService.stub_any_instance(:call, result) do
      post "/api/ramps/quotes", params: {
        tradeType: "sell", baseCurrencyAmount: 50,
        baseCurrencyCode: "usdc", quoteCurrencyCode: "eur", paymentMethod: "sepa"
      }
    end

    assert_response :ok
  end

  test "POST /api/ramps/quotes validates crypto for sell trades using baseCurrencyCode" do
    post "/api/ramps/quotes", params: {
      tradeType: "sell", baseCurrencyAmount: 50,
      baseCurrencyCode: "doge", quoteCurrencyCode: "eur", paymentMethod: "sepa"
    }
    assert_response :unprocessable_entity
    assert_equal "Invalid crypto currency", json_body["error"]
  end

  # ── limits ──────────────────────────────────────────────────────────

  test "POST /api/ramps/limits rejects invalid currency" do
    post "/api/ramps/limits", params: { provider: "moonpay", currencyCode: "doge", baseCurrencyCode: "eur", paymentMethod: "card" }
    assert_response :unprocessable_entity
    assert_equal "Invalid currency", json_body["error"]
  end

  test "POST /api/ramps/limits rejects invalid payment method" do
    post "/api/ramps/limits", params: { provider: "moonpay", currencyCode: "usdc", baseCurrencyCode: "eur", paymentMethod: "wire" }
    assert_response :unprocessable_entity
    assert_equal "Invalid payment method", json_body["error"]
  end

  test "POST /api/ramps/limits rejects blank base currency" do
    post "/api/ramps/limits", params: { provider: "moonpay", currencyCode: "usdc", baseCurrencyCode: "", paymentMethod: "card" }
    assert_response :unprocessable_entity
    assert_equal "Invalid base currency", json_body["error"]
  end

  test "POST /api/ramps/limits rejects unknown provider" do
    post "/api/ramps/limits", params: { provider: "unknown", currencyCode: "usdc", baseCurrencyCode: "eur", paymentMethod: "card" }
    assert_response :unprocessable_entity
    assert_equal "Unknown provider", json_body["error"]
  end

  test "POST /api/ramps/limits returns buy limits for moonpay" do
    result = ServiceBase::Result.new(success: true, min_buy_amount: 20.0, max_buy_amount: 10_000.0, min_sell_amount: 10.0, max_sell_amount: 5_000.0)

    Moonpay::FetchLimitsService.stub_any_instance(:call, result) do
      post "/api/ramps/limits", params: { provider: "moonpay", currencyCode: "usdc", baseCurrencyCode: "eur", paymentMethod: "card" }
    end

    assert_response :ok
    assert_equal 20.0, json_body["min_amount"]
    assert_equal 10_000.0, json_body["max_amount"]
  end

  test "POST /api/ramps/limits returns sell limits when tradeType is sell" do
    result = ServiceBase::Result.new(success: true, min_buy_amount: 20.0, max_buy_amount: 10_000.0, min_sell_amount: 10.0, max_sell_amount: 5_000.0)

    Moonpay::FetchLimitsService.stub_any_instance(:call, result) do
      post "/api/ramps/limits", params: { provider: "moonpay", tradeType: "sell", currencyCode: "usdc", baseCurrencyCode: "eur", paymentMethod: "card" }
    end

    assert_response :ok
    assert_equal 10.0, json_body["min_amount"]
    assert_equal 5_000.0, json_body["max_amount"]
  end

  test "POST /api/ramps/limits returns bad_gateway on service failure" do
    result = ServiceBase::Result.new(success: false, error: "API error")

    Moonpay::FetchLimitsService.stub_any_instance(:call, result) do
      post "/api/ramps/limits", params: { provider: "moonpay", currencyCode: "usdc", baseCurrencyCode: "eur", paymentMethod: "card" }
    end

    assert_response :bad_gateway
    assert_equal "API error", json_body["error"]
  end

  # ── badges ──────────────────────────────────────────────────────────

  test "POST /api/ramps/badges rejects unknown provider" do
    post "/api/ramps/badges", params: { provider: "unknown" }
    assert_response :unprocessable_entity
    assert_equal "Unknown provider", json_body["error"]
  end

  test "POST /api/ramps/badges returns id_verified true on success" do
    result = ServiceBase::Result.new(success: true, id_verified: true)

    Moonpay::FetchBadgesService.stub_any_instance(:call, result) do
      post "/api/ramps/badges", params: { provider: "moonpay" }
    end

    assert_response :ok
    assert json_body["id_verified"]
  end

  test "POST /api/ramps/badges returns id_verified false on failure" do
    result = ServiceBase::Result.new(success: false, error: "API error")

    Moonpay::FetchBadgesService.stub_any_instance(:call, result) do
      post "/api/ramps/badges", params: { provider: "moonpay" }
    end

    assert_response :ok
    assert_not json_body["id_verified"]
  end

  # ── verify_transaction ──────────────────────────────────────────────

  test "POST /api/ramps/verify_transaction rejects blank transaction ID" do
    post "/api/ramps/verify_transaction", params: { provider: "moonpay" }
    assert_response :unprocessable_entity
    assert_equal "Transaction ID is required", json_body["error"]
  end

  test "POST /api/ramps/verify_transaction rejects invalid transaction ID format" do
    post "/api/ramps/verify_transaction", params: { provider: "moonpay", transactionId: "not-a-uuid" }
    assert_response :unprocessable_entity
    assert_equal "Invalid transaction ID format", json_body["error"]
  end

  test "POST /api/ramps/verify_transaction rejects unknown provider" do
    post "/api/ramps/verify_transaction", params: { provider: "unknown", transactionId: "a1b2c3d4-e5f6-7890-abcd-ef1234567890" }
    assert_response :unprocessable_entity
    assert_equal "Unknown provider", json_body["error"]
  end

  test "POST /api/ramps/verify_transaction returns deposit details on success" do
    tx_id = "a1b2c3d4-e5f6-7890-abcd-ef1234567890"
    result = ServiceBase::Result.new(
      success: true,
      transaction_id: tx_id,
      status: "waitingForDeposit",
      base_currency_code: "usdc",
      base_currency_amount: "100.0",
      deposit_wallet_address: "0xMoonPayDepositWallet",
      deposit_wallet_address_tag: nil
    )

    Moonpay::VerifyTransactionService.stub_any_instance(:call, result) do
      post "/api/ramps/verify_transaction", params: { provider: "moonpay", transactionId: tx_id }
    end

    assert_response :ok
    assert_equal tx_id, json_body["transactionId"]
    assert_equal "usdc", json_body["baseCurrencyCode"]
    assert_equal "100.0", json_body["baseCurrencyAmount"]
    assert_equal "0xMoonPayDepositWallet", json_body["depositWalletAddress"]
    assert_nil json_body["depositWalletAddressTag"]
  end

  test "POST /api/ramps/verify_transaction returns error on service failure" do
    tx_id = "b2c3d4e5-f6a7-8901-bcde-f12345678901"
    result = ServiceBase::Result.new(success: false, error: "Transaction not found or not accessible")

    Moonpay::VerifyTransactionService.stub_any_instance(:call, result) do
      post "/api/ramps/verify_transaction", params: { provider: "moonpay", transactionId: tx_id }
    end

    assert_response :unprocessable_entity
    assert_equal "Transaction not found or not accessible", json_body["error"]
  end

  # ── payment_methods ─────────────────────────────────────────────────

  test "POST /api/ramps/payment_methods requires country code" do
    post "/api/ramps/payment_methods", params: { provider: "moonpay", currencyCode: "eur" }
    assert_response :unprocessable_entity
    assert_equal "Country code is required", json_body["error"]
  end

  test "POST /api/ramps/payment_methods requires currency code" do
    post "/api/ramps/payment_methods", params: { provider: "moonpay", countryCode: "PT" }
    assert_response :unprocessable_entity
    assert_equal "Currency code is required", json_body["error"]
  end

  test "POST /api/ramps/payment_methods rejects unknown provider" do
    post "/api/ramps/payment_methods", params: { provider: "unknown", countryCode: "PT", currencyCode: "eur" }
    assert_response :unprocessable_entity
    assert_equal "Unknown provider", json_body["error"]
  end

  test "POST /api/ramps/payment_methods returns methods for moonpay" do
    methods = [{ id: "card", name: "Credit Card", estimated_time: "~5 min" }]
    result = ServiceBase::Result.new(success: true, payment_methods: methods)

    Moonpay::FetchPaymentMethodsService.stub_any_instance(:call, result) do
      post "/api/ramps/payment_methods", params: { provider: "moonpay", countryCode: "PT", currencyCode: "eur" }
    end

    assert_response :ok
    assert_equal 1, json_body["payment_methods"].length
    assert_equal "card", json_body["payment_methods"].first["id"]
  end

  # ── transak: limits ────────────────────────────────────────────────

  test "POST /api/ramps/limits returns buy limits for transak" do
    result = ServiceBase::Result.new(success: true, min_buy_amount: 30.0, max_buy_amount: 5_000.0, min_sell_amount: 30.0, max_sell_amount: 5_000.0)

    Transak::FetchLimitsService.stub_any_instance(:call, result) do
      post "/api/ramps/limits", params: { provider: "transak", currencyCode: "usdc", baseCurrencyCode: "eur", paymentMethod: "card" }
    end

    assert_response :ok
    assert_equal 30.0, json_body["min_amount"]
    assert_equal 5_000.0, json_body["max_amount"]
  end

  test "POST /api/ramps/limits returns sell limits for transak" do
    result = ServiceBase::Result.new(success: true, min_buy_amount: 30.0, max_buy_amount: 5_000.0, min_sell_amount: 25.0, max_sell_amount: 3_000.0)

    Transak::FetchLimitsService.stub_any_instance(:call, result) do
      post "/api/ramps/limits", params: { provider: "transak", tradeType: "sell", currencyCode: "usdc", baseCurrencyCode: "eur", paymentMethod: "card" }
    end

    assert_response :ok
    assert_equal 25.0, json_body["min_amount"]
    assert_equal 3_000.0, json_body["max_amount"]
  end

  test "POST /api/ramps/limits returns bad_gateway on transak service failure" do
    result = ServiceBase::Result.new(success: false, error: "Transak API error")

    Transak::FetchLimitsService.stub_any_instance(:call, result) do
      post "/api/ramps/limits", params: { provider: "transak", currencyCode: "usdc", baseCurrencyCode: "eur", paymentMethod: "card" }
    end

    assert_response :bad_gateway
    assert_equal "Transak API error", json_body["error"]
  end

  # ── transak: badges ────────────────────────────────────────────────

  test "POST /api/ramps/badges returns id_verified false for transak" do
    post "/api/ramps/badges", params: { provider: "transak" }

    assert_response :ok
    assert_not json_body["id_verified"]
  end

  # ── transak: verify_transaction ────────────────────────────────────

  test "POST /api/ramps/verify_transaction returns details for transak" do
    tx_id = "c3d4e5f6-a7b8-9012-cdef-123456789012"
    result = ServiceBase::Result.new(
      success: true,
      transaction_id: tx_id,
      status: "COMPLETED",
      base_currency_code: "usdc",
      base_currency_amount: "50",
      deposit_wallet_address: "0xTransakWallet",
      deposit_wallet_address_tag: nil
    )

    Transak::VerifyTransactionService.stub_any_instance(:call, result) do
      post "/api/ramps/verify_transaction", params: { provider: "transak", transactionId: tx_id }
    end

    assert_response :ok
    assert_equal tx_id, json_body["transactionId"]
    assert_equal "COMPLETED", json_body["status"]
    assert_equal "0xTransakWallet", json_body["depositWalletAddress"]
  end

  test "POST /api/ramps/verify_transaction returns error on transak failure" do
    tx_id = "d4e5f6a7-b8c9-0123-def0-234567890123"
    result = ServiceBase::Result.new(success: false, error: "Order not found")

    Transak::VerifyTransactionService.stub_any_instance(:call, result) do
      post "/api/ramps/verify_transaction", params: { provider: "transak", transactionId: tx_id }
    end

    assert_response :unprocessable_entity
    assert_equal "Order not found", json_body["error"]
  end

  # ── transak: countries ─────────────────────────────────────────────

  test "POST /api/ramps/countries returns countries for transak" do
    countries = [{ code: "PT", name: "Portugal" }, { code: "FR", name: "France" }]
    result = ServiceBase::Result.new(success: true, countries:)

    Transak::FetchCountriesService.stub_any_instance(:call, result) do
      post "/api/ramps/countries", params: { provider: "transak" }
    end

    assert_response :ok
    assert_equal 2, json_body["countries"].length
    assert_equal "PT", json_body["countries"].first["code"]
  end

  test "POST /api/ramps/countries returns bad_gateway on transak failure" do
    result = ServiceBase::Result.new(success: false, error: "API error")

    Transak::FetchCountriesService.stub_any_instance(:call, result) do
      post "/api/ramps/countries", params: { provider: "transak" }
    end

    assert_response :bad_gateway
    assert_equal "API error", json_body["error"]
  end

  # ── transak: payment_methods ───────────────────────────────────────

  test "POST /api/ramps/payment_methods returns methods for transak" do
    methods = [{ id: "card", name: "Credit/Debit Card", estimated_time: "~5 min" }]
    result = ServiceBase::Result.new(success: true, payment_methods: methods)

    Transak::FetchPaymentMethodsService.stub_any_instance(:call, result) do
      post "/api/ramps/payment_methods", params: { provider: "transak", countryCode: "PT", currencyCode: "eur" }
    end

    assert_response :ok
    assert_equal 1, json_body["payment_methods"].length
    assert_equal "card", json_body["payment_methods"].first["id"]
  end

  test "POST /api/ramps/payment_methods returns bad_gateway on transak failure" do
    result = ServiceBase::Result.new(success: false, error: "API error")

    Transak::FetchPaymentMethodsService.stub_any_instance(:call, result) do
      post "/api/ramps/payment_methods", params: { provider: "transak", countryCode: "PT", currencyCode: "eur" }
    end

    assert_response :bad_gateway
    assert_equal "API error", json_body["error"]
  end

  private

  def json_body
    JSON.parse(response.body)
  end

  def sign_in_as(wallet)
    get test_login_path(wallet_id: wallet.id)
    assert_response :ok
  end
end
