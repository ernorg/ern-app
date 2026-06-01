# frozen_string_literal: true

require "test_helper"
require "webmock/minitest"

class Transak::AccessTokenServiceTest < ActiveSupport::TestCase
  TRANSAK_BASE_URL = "https://api-stg.transak.com"
  REFRESH_TOKEN_URL = "#{TRANSAK_BASE_URL}/partners/api/v2/refresh-token"

  setup do
    ENV["TRANSAK_API_KEY"] = "tk_test_key"
    ENV["TRANSAK_API_SECRET"] = "ts_test_secret"
    ENV["TRANSAK_PARTNER_API_URL"] = TRANSAK_BASE_URL
    Rails.cache.delete("transak_access_token")
  end

  test "returns failure when API key is blank" do
    ENV["TRANSAK_API_KEY"] = ""

    result = Transak::AccessTokenService.call

    assert result.failed?
    assert_equal "Provider is not configured", result.error
  end

  test "returns failure when API secret is blank" do
    ENV["TRANSAK_API_SECRET"] = ""

    result = Transak::AccessTokenService.call

    assert result.failed?
    assert_equal "Provider is not configured", result.error
  end

  test "returns access token on success" do
    stub_refresh_token_api(body: success_payload.to_json)

    result = Transak::AccessTokenService.call

    assert result.success?
    assert_equal "eyJ_test_token", result.access_token
  end

  test "sends correct headers and body" do
    stub = stub_refresh_token_api(body: success_payload.to_json)

    Transak::AccessTokenService.call

    assert_requested stub
    assert_requested(:post, REFRESH_TOKEN_URL) { |req|
      req.headers["Api-Secret"] == "ts_test_secret" &&
        JSON.parse(req.body)["apiKey"] == "tk_test_key"
    }
  end

  test "caches token on success" do
    stub_refresh_token_api(body: success_payload.to_json)

    with_memory_cache do
      Transak::AccessTokenService.call
      cached = Rails.cache.read("transak_access_token")

      assert_equal "eyJ_test_token", cached
    end
  end

  test "returns cached token without API call" do
    with_memory_cache do
      Rails.cache.write("transak_access_token", "cached_token")

      result = Transak::AccessTokenService.call

      assert result.success?
      assert_equal "cached_token", result.access_token
      assert_not_requested(:post, REFRESH_TOKEN_URL)
    end
  end

  test "returns failure on non-200 response" do
    stub_refresh_token_api(status: 401, body: { error: { message: "Unauthorized" } }.to_json)

    result = Transak::AccessTokenService.call

    assert result.failed?
    assert_match(/401/, result.error)
  end

  test "returns failure on invalid JSON" do
    stub_refresh_token_api(body: "not json")

    result = Transak::AccessTokenService.call

    assert result.failed?
    assert_match(/Invalid JSON/, result.error)
  end

  test "returns failure on network error" do
    stub_request(:post, REFRESH_TOKEN_URL).to_timeout

    result = Transak::AccessTokenService.call

    assert result.failed?
    assert_match(/Network error/, result.error)
  end

  test "returns failure when response is missing access token" do
    stub_refresh_token_api(body: { data: {} }.to_json)

    result = Transak::AccessTokenService.call

    assert result.failed?
    assert_match(/missing/i, result.error)
  end

  private

  def success_payload
    {
      data: {
        accessToken: "eyJ_test_token",
        expiresAt: (Time.now + 7.days).to_i
      }
    }
  end

  def stub_refresh_token_api(status: 200, body: "")
    stub_request(:post, REFRESH_TOKEN_URL)
      .to_return(status:, body:, headers: { "Content-Type" => "application/json" })
  end

  def with_memory_cache
    original = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    yield
  ensure
    Rails.cache = original
  end
end
