# frozen_string_literal: true

require "application_system_test_case"

class DashboardTest < ApplicationSystemTestCase
  # Vite tags are stubbed in test_helper so React never hydrates.
  # We assert against the raw HTML (Inertia embeds page props/translations
  # as JSON in a data-page attribute) to verify the controller delivers
  # the correct data to the frontend.

  test "visiting the root page" do
    visit root_url

    html = page.html
    assert_includes html, "Current APY"
    assert_includes html, "Balances"
    assert_includes html, "Current Earnings"
    assert_includes html, "Deposit"
    assert_includes html, "Withdraw"
    assert_includes html, "Connect Wallet"
  end

  test "visiting the dashboard with logged in wallet" do
    wallet = wallets(:user)
    sign_in_as(wallet)

    visit root_url

    html = page.html
    assert_includes html, "Current APY"
    assert_includes html, "Balances"
    assert_includes html, "Current Earnings"
    assert_includes html, "Deposit"
    assert_includes html, "Withdraw"
  end
end
