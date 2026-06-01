# frozen_string_literal: true

require "test_helper"

class Api::Bridge::QuotesControllerTest < ActionDispatch::IntegrationTest
  QUOTES_ENDPOINT = "/api/bridge/quotes"
  SYMBIOSIS_SWAP_URL = "https://api.symbiosis.finance/crosschain/v1/swap"

  def setup
    Config.find_or_create_by!(name: "ramp_swaps_enabled") { |c| c.value = "true" }
    @wallet = wallets(:user)
    sign_in_as(@wallet)
  end

  def valid_swap_body
    {
      tokenAmountIn: {
        address: "0x2260FAC5E5542a773Aa44fBCfeDf7C193bc2C599",
        amount: "10000000",
        chainId: 1,
        decimals: 8
      },
      tokenOut: {
        chainId: 3_652_501_241,
        address: "0x1DfC1e32d75b3f4Cb2F2B1BCEcAD984E99eeba05",
        symbol: "BTC",
        decimals: 8
      },
      from: "0x1234567890abcdef1234567890abcdef12345678",
      to: "bc1qw508d6qejxtdg4y5r3zarvary0c5xw7kv8f3t4",
      slippage: 100
    }.to_json
  end

  test "POST /api/bridge/quotes returns quotes array with symbiosis" do
    symbiosis_body = { tokenAmountOut: { amount: "9900000", decimals: 8, symbol: "BTC" } }.to_json

    stub_request(:post, SYMBIOSIS_SWAP_URL).to_return(status: 200, body: symbiosis_body, headers: { "Content-Type" => "application/json" })

    post QUOTES_ENDPOINT, params: valid_swap_body, headers: { "Content-Type" => "application/json" }

    assert_response :ok
    json = JSON.parse(response.body)
    assert_kind_of Array, json["quotes"]
    assert_equal 1, json["quotes"].length

    symbiosis = json["quotes"].first
    assert_equal "symbiosis", symbiosis["provider"]
    assert_equal 200, symbiosis["status"]
    assert_equal "9900000", symbiosis["tokenAmountOut"]["amount"]
  end

  test "POST /api/bridge/quotes includes failed provider quotes" do
    error_body = { code: 400, message: "Amount too low" }.to_json

    stub_request(:post, SYMBIOSIS_SWAP_URL).to_return(status: 400, body: error_body)

    post QUOTES_ENDPOINT, params: valid_swap_body, headers: { "Content-Type" => "application/json" }

    assert_response :ok
    json = JSON.parse(response.body)
    symbiosis = json["quotes"].first
    assert_equal "symbiosis", symbiosis["provider"]
    assert_equal 400, symbiosis["status"]
    assert_equal "Amount too low", symbiosis["message"]
  end

  test "POST /api/bridge/quotes handles upstream timeout" do
    stub_request(:post, SYMBIOSIS_SWAP_URL).to_timeout

    post QUOTES_ENDPOINT, params: valid_swap_body, headers: { "Content-Type" => "application/json" }

    assert_response :ok
    json = JSON.parse(response.body)
    symbiosis = json["quotes"].first
    assert_equal "symbiosis", symbiosis["provider"]
    assert_equal 504, symbiosis["status"]
    assert_equal "Upstream timeout", symbiosis["error"]
  end

  test "POST /api/bridge/quotes handles unexpected upstream error" do
    stub_request(:post, SYMBIOSIS_SWAP_URL).to_raise(StandardError.new("connection reset"))

    post QUOTES_ENDPOINT, params: valid_swap_body, headers: { "Content-Type" => "application/json" }

    assert_response :ok
    json = JSON.parse(response.body)
    symbiosis = json["quotes"].first
    assert_equal "symbiosis", symbiosis["provider"]
    assert_equal 502, symbiosis["status"]
    assert_equal "Upstream request failed", symbiosis["error"]
  end

  test "POST /api/bridge/quotes sends partner id to symbiosis" do
    stub_request(:post, SYMBIOSIS_SWAP_URL)
      .with(headers: { "X-Partner-Id" => "ern" })
      .to_return(status: 200, body: "{}")

    post QUOTES_ENDPOINT, params: valid_swap_body, headers: { "Content-Type" => "application/json" }

    assert_response :ok
    assert_requested :post, SYMBIOSIS_SWAP_URL, headers: { "X-Partner-Id" => "ern" }
  end

  test "POST /api/bridge/quotes forwards request body to upstream" do
    expected_body = JSON.parse(valid_swap_body)

    stub_request(:post, SYMBIOSIS_SWAP_URL)
      .with(body: expected_body)
      .to_return(status: 200, body: "{}")

    post QUOTES_ENDPOINT, params: valid_swap_body, headers: { "Content-Type" => "application/json" }

    assert_response :ok
    assert_requested :post, SYMBIOSIS_SWAP_URL, body: expected_body
  end

  test "POST /api/bridge/quotes forwards chainId and decimals as integers" do
    stub_request(:post, SYMBIOSIS_SWAP_URL).to_return(status: 200, body: "{}")

    post QUOTES_ENDPOINT, params: valid_swap_body, headers: { "Content-Type" => "application/json" }

    assert_response :ok
    sent_body = JSON.parse(WebMock::RequestRegistry.instance.requested_signatures.hash.keys.last.body)
    assert_kind_of Integer, sent_body["tokenAmountIn"]["chainId"]
    assert_kind_of Integer, sent_body["tokenAmountIn"]["decimals"]
    assert_kind_of Integer, sent_body["tokenOut"]["chainId"]
    assert_kind_of Integer, sent_body["tokenOut"]["decimals"]
    assert_kind_of Integer, sent_body["slippage"]
  end

  test "POST /api/bridge/quotes returns unauthorized without wallet session" do
    delete "/api/wallets"

    post QUOTES_ENDPOINT, params: valid_swap_body, headers: { "Content-Type" => "application/json" }

    assert_response :unauthorized
  end

  private

  def sign_in_as(wallet)
    get test_login_path(wallet_id: wallet.id)
    assert_response :ok
  end
end
