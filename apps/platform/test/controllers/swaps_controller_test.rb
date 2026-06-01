# frozen_string_literal: true

require "test_helper"

class SwapsControllerTest < ActionDispatch::IntegrationTest
  setup do
    Config.find_or_create_by!(name: "ramp_swaps_enabled") { |c| c.value = "true" }
  end

  test "GET /swaps renders the swaps page" do
    get "/swaps"

    assert_response :ok
  end

  test "GET /swaps with locale prefix renders the swaps page" do
    get "/pt-br/swaps"

    assert_response :ok
  end
end
