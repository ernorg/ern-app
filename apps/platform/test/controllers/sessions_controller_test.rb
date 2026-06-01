# frozen_string_literal: true

require "test_helper"

class SessionsControllerTest < ActionDispatch::IntegrationTest
  include ActiveSupport::Testing::TimeHelpers
  include RackAttackHelper

  def setup
    OmniAuth.config.test_mode = true
  end

  def teardown
    OmniAuth.config.test_mode = false
    OmniAuth.config.mock_auth[:google_oauth2] = nil
  end

  def mock_google_auth(email:, name: "Test User", image: "https://example.com/photo.jpg")
    OmniAuth.config.mock_auth[:google_oauth2] = OmniAuth::AuthHash.new({
      provider: "google_oauth2",
      uid: "123456",
      info: { email:, name:, image: }
    })
  end

  test "creates session for @ern.app email" do
    mock_google_auth(email: "user@ern.app")

    get "/auth/google_oauth2/callback"

    assert_redirected_to "/admin"
    assert session[:user_email].present?
    assert_equal "user@ern.app", session[:user_email]
    assert session[:user_id].present?
  end

  test "stores name and avatar from google profile" do
    mock_google_auth(email: "user@ern.app", name: "Diogo Cera", image: "https://lh3.google.com/photo.jpg")

    get "/auth/google_oauth2/callback"

    user = User.find_by(email: "user@ern.app")
    assert_equal "Diogo Cera", user.name
    assert_equal "https://lh3.google.com/photo.jpg", user.avatar_url
  end

  test "assigns member role to new users" do
    mock_google_auth(email: "newuser@ern.app")

    get "/auth/google_oauth2/callback"

    user = User.find_by(email: "newuser@ern.app")
    assert user.present?
    assert user.member_role?
  end

  test "rejects non-ern.app emails" do
    mock_google_auth(email: "user@gmail.com")

    get "/auth/google_oauth2/callback"

    assert_redirected_to admin_login_path
    assert_nil session[:user_email]
  end

  test "reuses existing user for returning login" do
    mock_google_auth(email: "existing@ern.app")

    get "/auth/google_oauth2/callback"
    first_user_id = session[:user_id]

    post "/logout"

    mock_google_auth(email: "existing@ern.app")
    get "/auth/google_oauth2/callback"

    assert_equal first_user_id, session[:user_id]
    assert_equal 1, User.where(email: "existing@ern.app").count
  end

  test "logout clears session" do
    mock_google_auth(email: "user@ern.app")
    get "/auth/google_oauth2/callback"

    assert session[:user_email].present?

    post "/logout"

    assert_nil session[:user_email]
    assert_nil session[:user_id]
    assert_redirected_to admin_login_path
  end

  test "POST logout clears session" do
    mock_google_auth(email: "user@ern.app")
    get "/auth/google_oauth2/callback"

    assert session[:user_email].present?

    post "/logout"

    assert_nil session[:user_email]
    assert_nil session[:user_id]
    assert_redirected_to admin_login_path
  end

  test "failure redirects to login" do
    get "/auth/failure"

    assert_redirected_to admin_login_path
  end

  test "omniauth middleware failure does not leak details in redirect URL" do
    OmniAuth.config.mock_auth[:google_oauth2] = :invalid_credentials

    get "/auth/google_oauth2/callback"

    assert_redirected_to "/auth/failure"
    assert_not_includes response.location, "?"
  end

  test "POST /auth/google_oauth2 respects login rate limit" do
    within_fixed_rate_limit_window do
      with_isolated_rack_attack_cache do
        test_ip = "192.168.1.102"
        test_env = {
          "REMOTE_ADDR" => test_ip,
          "HTTP_X_FORWARDED_FOR" => test_ip
        }

        5.times do |i|
          post "/auth/google_oauth2", env: test_env
          assert_response :redirect, "Request #{i + 1} should succeed"
        end

        post "/auth/google_oauth2", env: test_env
        assert_response :too_many_requests, "6th request should be rate limited"
        assert_not_nil response.headers["Retry-After"]
      end
    end
  end

  test "POST /auth/google_oauth2 rate limit uses remote_ip" do
    within_fixed_rate_limit_window do
      with_isolated_rack_attack_cache do
        client_ip = "198.51.100.10"
        proxy_ip = "127.0.0.1"

        5.times do |i|
          post "/auth/google_oauth2", env: {
            "REMOTE_ADDR" => proxy_ip,
            "HTTP_X_FORWARDED_FOR" => "#{client_ip}, #{proxy_ip}",
            "HTTP_CF_CONNECTING_IP" => "203.0.113.#{i + 1}"
          }
          assert_response :redirect, "Request #{i + 1} should succeed"
        end

        post "/auth/google_oauth2", env: {
          "REMOTE_ADDR" => proxy_ip,
          "HTTP_X_FORWARDED_FOR" => "#{client_ip}, #{proxy_ip}",
          "HTTP_CF_CONNECTING_IP" => "203.0.113.200"
        }
        assert_response :too_many_requests, "6th request should be rate limited"
        assert_not_nil response.headers["Retry-After"]
      end
    end
  end

  test "GET /admin/login respects admin rate limit" do
    within_fixed_rate_limit_window do
      with_isolated_rack_attack_cache do
        with_throttle_limit("req/ip/admin", limit: 3) do
          test_ip = "192.168.1.103"
          test_env = {
            "REMOTE_ADDR" => test_ip,
            "HTTP_X_FORWARDED_FOR" => test_ip
          }

          3.times do |i|
            get admin_login_path, env: test_env
            assert_response :ok, "Request #{i + 1} should succeed"
          end

          get admin_login_path, env: test_env
          assert_response :too_many_requests, "4th request should be rate limited"
          assert_not_nil response.headers["Retry-After"]
        end
      end
    end
  end

  test "GET /admin respects admin section rate limit" do
    within_fixed_rate_limit_window do
      with_isolated_rack_attack_cache do
        with_throttle_limit("req/ip/admin", limit: 3) do
          test_ip = "192.168.1.104"
          test_env = {
            "REMOTE_ADDR" => test_ip,
            "HTTP_X_FORWARDED_FOR" => test_ip
          }

          3.times do |i|
            get "/admin", env: test_env
            assert_response :redirect, "Request #{i + 1} should succeed"
          end

          get "/admin", env: test_env
          assert_response :too_many_requests, "4th request should be rate limited"
          assert_not_nil response.headers["Retry-After"]
        end
      end
    end
  end
end
