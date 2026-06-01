# frozen_string_literal: true

require "test_helper"

class Api::CsrfControllerTest < ActionDispatch::IntegrationTest
  include ActiveSupport::Testing::TimeHelpers
  include RackAttackHelper

  test "GET /api/csrf returns a csrf token" do
    get api_csrf_path
    assert_response :ok

    json_response = JSON.parse(response.body)
    assert json_response["csrf_token"].present?
  end

  test "GET /api/csrf respects API rate limit" do
    within_fixed_rate_limit_window do
      with_isolated_rack_attack_cache do
        with_throttle_limit("req/ip/api", limit: 3) do
          test_ip = "192.168.1.101"
          test_env = { "REMOTE_ADDR" => test_ip, "HTTP_X_FORWARDED_FOR" => test_ip }

          3.times do |i|
            get api_csrf_path, env: test_env
            assert_response :ok, "Request #{i + 1} should succeed"
          end

          get api_csrf_path, env: test_env
          assert_response :too_many_requests, "4th request should be rate limited"

          json_response = JSON.parse(response.body)
          assert_match(/Too many requests/, json_response["error"])
          assert_not_nil response.headers["Retry-After"]
        end
      end
    end
  end
end
