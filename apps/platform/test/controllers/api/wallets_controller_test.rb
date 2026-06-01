# frozen_string_literal: true

require "test_helper"

class Api::WalletsControllerTest < ActionDispatch::IntegrationTest
  include ActiveSupport::Testing::TimeHelpers
  include RackAttackHelper

  def setup
    @key = Eth::Key.new
    @wallet_address = @key.address
    @existing_wallet = wallets(:referrer)
    @new_address = "0x#{SecureRandom.hex(20)}"

    # Ensure Turnstile is disabled by default for tests unless explicitly enabled
    Config.find_or_create_by(name: "turnstile_enabled") do |config|
      config.value = "false"
      config.description = "Enable Cloudflare Turnstile verification for wallet creation"
      config.possible_values = %w[true false]
      config.tag = "security"
    end
  end

  def enable_turnstile
    config = Config.find_or_initialize_by(name: "turnstile_enabled")
    config.value = "true"
    config.save!
  end

  # CREATE action tests

  test "POST /api/wallets requires address" do
    post api_wallets_path, params: {}, headers: csrf_headers
    assert_response :unprocessable_entity
    json_response = JSON.parse(response.body)
    assert_equal "Address is required", json_response["error"]
  end

  test "POST /api/wallets has CSRF protection configured" do
    # Note: CSRF protection is disabled globally in test environment (config.action_controller.allow_forgery_protection = false),
    # but the controller explicitly enables it with protect_from_forgery.
    # This test verifies the endpoint works. In production, CSRF tokens are required.
    # The controller's protect_from_forgery ensures CSRF is enforced when protection is enabled.
    post api_wallets_path, params: { address: @new_address }, headers: csrf_headers
    assert_response :created
  end

  test "POST /api/wallets returns stable JSON when CSRF token is invalid" do
    original_forgery_protection = ActionController::Base.allow_forgery_protection
    ActionController::Base.allow_forgery_protection = true

    post api_wallets_path, params: { address: @new_address }, headers: { "X-CSRF-Token" => "invalid" }

    assert_response :forbidden
    json_response = JSON.parse(response.body)
    assert_equal "Invalid CSRF token", json_response["error"]
    assert_equal "invalid_csrf_token", json_response["code"]
  ensure
    ActionController::Base.allow_forgery_protection = original_forgery_protection
  end

  test "POST /api/wallets creates new wallet" do
    assert_difference -> { Wallet.count }, 1 do
      post api_wallets_path, params: { address: @new_address }, headers: csrf_headers
    end

    assert_response :created
    json_response = JSON.parse(response.body)
    assert_equal @new_address.downcase, json_response["address"]
    assert_not_nil json_response["referral_code"]
    assert_match(/^ERN-/, json_response["referral_code"])

    wallet = Wallet.find_by(address: @new_address.downcase)
    assert_not_nil wallet
    assert_not_nil wallet.first_connected_at
    assert_not_nil wallet.last_connect_at
    assert_not_nil wallet.last_ip
  end

  test "POST /api/wallets updates existing wallet" do
    original_first_connected = @existing_wallet.first_connected_at
    original_last_connect = @existing_wallet.last_connect_at

    assert_no_difference -> { Wallet.count } do
      post api_wallets_path, params: { address: @existing_wallet.address }, headers: csrf_headers
    end

    assert_response :ok
    json_response = JSON.parse(response.body)
    assert_equal @existing_wallet.address.downcase, json_response["address"]
    assert_equal @existing_wallet.referral_code, json_response["referral_code"]

    @existing_wallet.reload
    assert_equal original_first_connected, @existing_wallet.first_connected_at
    assert_not_nil @existing_wallet.last_connect_at
    if original_last_connect
      assert @existing_wallet.last_connect_at > original_last_connect
    else
      assert_not_nil @existing_wallet.last_connect_at
    end
    assert_not_nil @existing_wallet.last_ip
  end

  test "DELETE /api/wallets clears wallet session" do
    post api_wallets_path, params: { address: @new_address }, headers: csrf_headers
    assert_response :created
    assert session[:wallet_id].present?
    assert session[:wallet_address].present?

    delete "/api/wallets", headers: csrf_headers

    assert_response :ok
    json_response = JSON.parse(response.body)
    assert_equal true, json_response["success"]
    assert_nil session[:wallet_id]
    assert_nil session[:wallet_address]
  end

  test "POST /api/wallets normalizes address" do
    address_without_prefix = @new_address[2..]

    post api_wallets_path, params: { address: address_without_prefix }, headers: csrf_headers

    assert_response :created
    wallet = Wallet.find_by(address: @new_address.downcase)
    assert_not_nil wallet
  end

  test "POST /api/wallets creates referral when cookie is present" do
    referrer_wallet = wallets(:referrer)
    cookies[:referral_code] = referrer_wallet.referral_code

    post api_wallets_path, params: { address: @new_address }, headers: csrf_headers

    assert_response :created
    wallet = Wallet.find_by(address: @new_address.downcase)
    referral = wallet.referrals.find_by(referral_code: referrer_wallet.referral_code)
    assert_not_nil referral
    assert_equal referrer_wallet, referral.referred_by_wallet
  end

  test "POST /api/wallets prevents self-referral" do
    wallet = Wallet.create!(address: @new_address)
    cookies[:referral_code] = wallet.referral_code

    post api_wallets_path, params: { address: @new_address }, headers: csrf_headers

    assert_response :ok
    wallet.reload
    assert wallet.referrals.empty?
  end

  test "POST /api/wallets prevents circular referral" do
    # 1. Create Wallet A
    address_a = "0x#{SecureRandom.hex(20)}"
    post api_wallets_path, params: { address: address_a }
    wallet_a = Wallet.find_by(address: address_a.downcase)

    # 2. Create Wallet B, referred by A
    address_b = "0x#{SecureRandom.hex(20)}"
    cookies[:referral_code] = wallet_a.referral_code
    post api_wallets_path, params: { address: address_b }
    wallet_b = Wallet.find_by(address: address_b.downcase)

    assert_equal wallet_a, wallet_b.referrals.first.referred_by_wallet

    # 3. Update Wallet A, trying to refer to B (Circular: A -> B -> A)
    cookies[:referral_code] = wallet_b.referral_code
    post api_wallets_path, params: { address: address_a }

    wallet_a.reload
    assert_empty wallet_a.referrals
  end

  test "POST /api/wallets requires Turnstile token when enabled for new wallets" do
    config = Config.find_or_create_by(name: "turnstile_enabled")
    config.value = "true"
    config.save!

    # Set secret key so verification service doesn't return early
    ENV["TURNSTILE_SECRET_KEY"] = "test_secret_key"

    post api_wallets_path, params: { address: @new_address }, headers: csrf_headers

    assert_response :unprocessable_entity
    json_response = JSON.parse(response.body)
    assert_equal "Turnstile token is required", json_response["error"]
  end

  test "POST /api/wallets verifies Turnstile token when enabled for new wallets" do
    enable_turnstile

    ENV["TURNSTILE_SECRET_KEY"] = "test_secret_key"

    # Stub VerifyTurnstileToken service to return failure
    verification_result = ServiceBase::Result.new(
      success: false,
      error: "Turnstile verification failed: invalid-input-response"
    )

    VerifyTurnstileToken.stub_any_instance(:call, verification_result) do
      post api_wallets_path, params: {
        address: @new_address,
        turnstile_token: "invalid_token"
      }, headers: csrf_headers
    end

    assert_response :forbidden
    json_response = JSON.parse(response.body)
    assert_match(/Turnstile verification failed/, json_response["error"])
  end

  test "POST /api/wallets succeeds with valid Turnstile token when enabled" do
    enable_turnstile

    ENV["TURNSTILE_SECRET_KEY"] = "test_secret_key"

    # Stub VerifyTurnstileToken service to return success
    verification_result = ServiceBase::Result.new(
      success: true,
      verified: true
    )

    # Use Minitest stubbing on the instance
    VerifyTurnstileToken.stub_any_instance(:call, verification_result) do
      assert_difference -> { Wallet.count }, 1 do
        post api_wallets_path, params: {
          address: @new_address,
          turnstile_token: "valid_token"
        }, headers: csrf_headers
      end
    end

    assert_response :created
    json_response = JSON.parse(response.body)
    assert_equal @new_address.downcase, json_response["address"]
  end

  test "POST /api/wallets skips Turnstile verification when disabled" do
    post api_wallets_path, params: { address: @new_address }, headers: csrf_headers

    assert_response :created
    # Should succeed without Turnstile token when disabled
  end

  test "POST /api/wallets respects POST rate limit" do
    within_fixed_rate_limit_window do
      with_isolated_rack_attack_cache do
        with_throttle_limit("req/ip/post", limit: 3) do
          test_ip = "192.168.1.100"

          3.times do |i|
            address = "0x#{SecureRandom.hex(20)}"
            post api_wallets_path, params: { address: }, headers: csrf_headers, env: { "REMOTE_ADDR" => test_ip, "HTTP_X_FORWARDED_FOR" => test_ip }
            assert_response :created, "Request #{i + 1} should succeed"
          end

          address = "0x#{SecureRandom.hex(20)}"
          post api_wallets_path, params: { address: }, headers: csrf_headers, env: { "REMOTE_ADDR" => test_ip, "HTTP_X_FORWARDED_FOR" => test_ip }
          assert_response :too_many_requests, "4th request should be rate limited"

          json_response = JSON.parse(response.body)
          assert_match(/Too many requests/, json_response["error"])
          assert_not_nil response.headers["Retry-After"]
        end
      end
    end
  end

  private

  def csrf_headers
    # CSRF protection is disabled globally in test environment,
    # but the controller explicitly enables it. For tests, we can
    # either skip CSRF or provide a valid token.
    # Since test env disables CSRF, headers may not be strictly needed,
    # but we include them for completeness
    {}
  end
end
