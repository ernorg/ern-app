# frozen_string_literal: true

require "application_system_test_case"

class BridgeTest < ApplicationSystemTestCase
  test "visiting the bridge page shows key elements" do
    visit "/swaps?tab=bridge"

    assert_text "WBTC"
    assert_text "BTC"
    assert_text "Ethereum"
    assert_text "Bitcoin"
    assert_text "Connect Wallet"
  end

  test "bridge page shows amount input and percentage buttons" do
    visit "/swaps?tab=bridge"

    assert_selector "input[inputmode='decimal']"
    assert_text "25%"
    assert_text "50%"
    assert_text "75%"
    assert_text "Max"
  end

  test "bridge page shows BTC recipient address input" do
    visit "/swaps?tab=bridge"

    assert_selector "input[placeholder]"
    assert_text "I confirm this is my self-custodial BTC wallet address."
  end

  test "bridge page shows CEXs card with Binance and Kraken" do
    visit "/swaps?tab=bridge"

    assert_text "CEXs"
    assert_text "Alternatively"
    assert_text "Binance"
    assert_text "Kraken"
  end

  test "visiting the bridge page with logged in wallet" do
    wallet = wallets(:user)
    sign_in_as(wallet)

    visit "/swaps?tab=bridge"

    assert_text "WBTC"
    assert_text "BTC"
    assert_text "Balance"
  end
end
