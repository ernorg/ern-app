# frozen_string_literal: true

require "test_helper"

class Bridge::SymbiosisSwapTest < ActiveSupport::TestCase
  SYMBIOSIS_SWAP_URL = "https://api.symbiosis.finance/crosschain/v1/swap"

  def swap_body
    { tokenAmountIn: { amount: "10000000" } }.to_json
  end

  test "returns success with parsed body on 200" do
    upstream = { tokenAmountOut: { amount: "9900000", decimals: 8, symbol: "BTC" } }.to_json
    stub_request(:post, SYMBIOSIS_SWAP_URL).to_return(status: 200, body: upstream)

    result = Bridge::SymbiosisSwap.call(swap_body)

    assert result.success?
    assert_equal "symbiosis", result.provider
    assert_equal 200, result.status
    assert_equal "9900000", result.body["tokenAmountOut"]["amount"]
  end

  test "returns failure with parsed body on 4xx" do
    upstream = { code: 400, message: "Amount too low" }.to_json
    stub_request(:post, SYMBIOSIS_SWAP_URL).to_return(status: 400, body: upstream)

    result = Bridge::SymbiosisSwap.call(swap_body)

    assert result.failed?
    assert_equal 400, result.status
    assert_equal "Amount too low", result.body["message"]
  end

  test "returns failure with 504 on timeout" do
    stub_request(:post, SYMBIOSIS_SWAP_URL).to_timeout

    result = Bridge::SymbiosisSwap.call(swap_body)

    assert result.failed?
    assert_equal 504, result.status
    assert_equal "Upstream timeout", result.body["error"]
  end

  test "returns failure with 502 on unexpected error" do
    stub_request(:post, SYMBIOSIS_SWAP_URL).to_raise(StandardError.new("boom"))

    result = Bridge::SymbiosisSwap.call(swap_body)

    assert result.failed?
    assert_equal 502, result.status
    assert_equal "Upstream request failed", result.body["error"]
  end

  test "sends partner id header" do
    stub_request(:post, SYMBIOSIS_SWAP_URL)
      .with(headers: { "X-Partner-Id" => "ern" })
      .to_return(status: 200, body: "{}")

    Bridge::SymbiosisSwap.call(swap_body)

    assert_requested :post, SYMBIOSIS_SWAP_URL, headers: { "X-Partner-Id" => "ern" }
  end

  test "forwards raw body to upstream" do
    stub_request(:post, SYMBIOSIS_SWAP_URL)
      .with(body: swap_body)
      .to_return(status: 200, body: "{}")

    Bridge::SymbiosisSwap.call(swap_body)

    assert_requested :post, SYMBIOSIS_SWAP_URL, body: swap_body
  end

  test "returns failure with raw body on non-JSON 4xx/5xx response" do
    stub_request(:post, SYMBIOSIS_SWAP_URL)
      .to_return(status: 502, body: "<html>Bad Gateway</html>")

    result = Bridge::SymbiosisSwap.call(swap_body)

    assert result.failed?
    assert_equal 502, result.status
    assert_equal "Invalid upstream response", result.body["error"]
  end

  test "returns failure with raw body on non-JSON 2xx response" do
    stub_request(:post, SYMBIOSIS_SWAP_URL)
      .to_return(status: 200, body: "OK")

    result = Bridge::SymbiosisSwap.call(swap_body)

    assert result.failed?
    assert_equal 502, result.status
    assert_equal "Invalid upstream response", result.body["error"]
  end
end
