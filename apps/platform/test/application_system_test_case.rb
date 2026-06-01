# frozen_string_literal: true

require "test_helper"

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1400 ] do |options|
    options.add_argument("--disable-gpu")
    options.add_argument("--no-sandbox")
    options.add_argument("--disable-dev-shm-usage")
  end

  Capybara.default_max_wait_time = 10

  # Sign in a wallet for system tests by visiting a test-only login route
  # This sets the session cookies that identify the logged-in wallet
  def sign_in_as(wallet)
    visit "#{test_login_path}?wallet_id=#{wallet.id}"
  end
end
