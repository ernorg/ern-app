# frozen_string_literal: true

require "application_system_test_case"

class RampTest < ApplicationSystemTestCase
  # Vite tags are stubbed in test_helper so React never hydrates.
  # We assert against the raw HTML (Inertia embeds page props/translations
  # as JSON in a data-page attribute) to verify the controller delivers
  # the correct data to the frontend.

  setup do
    config = Config.find_or_create_by!(name: "ramp_swaps_enabled") { |c| c.value = "true" }
    config.update!(value: "true")
  end

  test "ramp page includes buy/sell translations" do
    visit "/swaps"

    html = page.html
    assert_includes html, "Buy"
    assert_includes html, "Sell"
  end

  test "ramp page includes quote translations" do
    visit "/swaps"

    assert_includes page.html, "Enter an amount to see quotes."
  end

  test "ramp page includes asset label" do
    visit "/swaps"

    assert_includes page.html, "Ethereum Mainnet"
  end

  test "ramp page includes moonpay api key prop" do
    visit "/swaps"

    assert_includes page.html, "moonpay_api_key"
  end

  test "ramp page with logged in wallet renders" do
    wallet = wallets(:user)
    sign_in_as(wallet)

    visit "/swaps"

    html = page.html
    assert_includes html, "Buy"
    assert_includes html, "Sell"
  end
end
