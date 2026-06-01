# frozen_string_literal: true

require "vcr"
require "webmock/minitest"

VCR.configure do |config|
  config.cassette_library_dir = "test/vcr_cassettes"
  config.hook_into :webmock

  # Allow localhost connections for integration tests against Anvil
  config.ignore_localhost = true

  # Block all external HTTP when no cassette is loaded — tests must stub or record
  config.allow_http_connections_when_no_cassette = false

  # Filter sensitive data
  config.filter_sensitive_data("<HARVESTER_PRIVATE_KEY>") { ENV.fetch("HARVESTER_PRIVATE_KEY", nil) }
  config.filter_sensitive_data("<ETH_RPC_URL>") { ENV.fetch("ETH_RPC_URL", nil) }

  # Record mode options:
  # :none - Only replay, never record (CI mode)
  # :new_episodes - Record new requests, replay existing
  # :once - Record once, then replay
  config.default_cassette_options = {
    record: :once,
    match_requests_on: %i[method uri body]
  }
end
