# frozen_string_literal: true

# The eth gem is used for cryptographic utilities (signing, hashing, etc.)
# For RPC calls, we use a simple HTTP client in ContractEventPollerJob
begin
  require "eth"
rescue LoadError => e
  Rails.logger.warn "eth gem not loaded: #{e.message}"
end
