ENV["RAILS_ENV"] ||= "test"
ENV["AIKIDO_DISABLED"] = "true"
ENV["VITE_ERN_USDC_ADDRESS"] ||= "0x1111111111111111111111111111111111111111"
ENV["VITE_ERN_USDT_ADDRESS"] ||= "0x3333333333333333333333333333333333333333"
ENV["VITE_INACTIVE_ERN_ADDRESS"] ||= "0x5555555555555555555555555555555555555555"
ENV["VITE_NEW_ERN_ADDRESS"] ||= "0x7777777777777777777777777777777777777777"
ENV["VITE_USDC_ADDRESS"] ||= "0x2222222222222222222222222222222222222222"
ENV["VITE_USDT_ADDRESS"] ||= "0x4444444444444444444444444444444444444444"
ENV["VITE_WBTC_ADDRESS"] ||= "0x6666666666666666666666666666666666666666"
require_relative "../config/environment"
require "rails/test_help"
require "minitest/mock"
require "minitest/stub_any_instance"

module TestViteTagsStub
  def vite_react_refresh_tag(*, **)
    "".html_safe
  end

  def vite_client_tag(*, **)
    "".html_safe
  end

  def vite_typescript_tag(*, **)
    "".html_safe
  end
end

ActionView::Base.prepend(TestViteTagsStub)

# Load support files
Dir[Rails.root.join("test/support/**/*.rb")].each { |f| require f }

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # Add more helper methods to be used by all tests here...
  end
end
