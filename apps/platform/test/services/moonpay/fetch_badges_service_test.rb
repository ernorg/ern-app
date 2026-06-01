# frozen_string_literal: true

require "test_helper"
require "webmock/minitest"

class Moonpay::FetchBadgesServiceTest < ActiveSupport::TestCase
  WALLET_ADDRESS = "0xd8dA6BF26964aF9D7eEd9e03E53415D37aA96045"

  setup do
    ENV["MOONPAY_SECRET_KEY"] = "sk_test_key"
  end

  test "returns id_verified true when hasKyc is true" do
    stub_badges_api(body: { hasKyc: true, availability: "available" }.to_json)

    result = Moonpay::FetchBadgesService.call(wallet_address: WALLET_ADDRESS)

    assert result.success?
    assert result.id_verified
    assert_equal "available", result.availability
  end

  test "returns id_verified false when hasKyc is false" do
    stub_badges_api(body: { hasKyc: false, availability: "available" }.to_json)

    result = Moonpay::FetchBadgesService.call(wallet_address: WALLET_ADDRESS)

    assert result.success?
    assert_not result.id_verified
  end

  test "fails when secret key is blank" do
    ENV["MOONPAY_SECRET_KEY"] = ""

    result = Moonpay::FetchBadgesService.call(wallet_address: WALLET_ADDRESS)

    assert result.failed?
    assert_equal "Provider is not configured", result.error
  end

  test "fails when wallet address is blank" do
    result = Moonpay::FetchBadgesService.call(wallet_address: "")

    assert result.failed?
    assert_equal "Wallet address is required", result.error
  end

  test "fails on non-200 API response" do
    stub_badges_api(status: 401, body: "Unauthorized")

    result = Moonpay::FetchBadgesService.call(wallet_address: WALLET_ADDRESS)

    assert result.failed?
    assert_match(/returned 401/, result.error)
  end

  test "fails on invalid JSON" do
    stub_badges_api(body: "not json")

    result = Moonpay::FetchBadgesService.call(wallet_address: WALLET_ADDRESS)

    assert result.failed?
    assert_equal "Invalid response from MoonPay", result.error
  end

  test "fails on network error" do
    stub_request(:get, /api\.moonpay\.com\/v3\/customers\/badges/).to_timeout

    result = Moonpay::FetchBadgesService.call(wallet_address: WALLET_ADDRESS)

    assert result.failed?
    assert_equal "Failed to fetch badges", result.error
  end

  private

  def stub_badges_api(status: 200, body: "")
    stub_request(:get, /api\.moonpay\.com\/v3\/customers\/badges/)
      .to_return(status:, body:, headers: { "Content-Type" => "application/json" })
  end
end
