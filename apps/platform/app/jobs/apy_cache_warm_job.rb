# frozen_string_literal: true

# Pre-warms all APY caches so user-facing requests never compute APY inline.
#
# Runs every 10 minutes (see config/recurring.yml). Cache TTL is 20 minutes,
# so values are always refreshed well before expiry.
#
# Caches two things per active contract:
#   1. Trailing APY (7/30/90-day averages from weekly_contract_snapshots)
#   2. Current blended APY (live provider rates from Aave/Spark/Hodl via YieldBlender)
#
# The current blended APY is the expensive one — it calls external APIs
# (Aave GraphQL, DefiLlama) which can take 200ms–2s each. Running those here
# in the background keeps them off the request path entirely.
class ApyCacheWarmJob < ApplicationJob
  queue_as :default
  limits_concurrency to: 1, key: "apy_cache_warm", on_conflict: :discard

  def perform
    Contract.active.find_each do |contract|
      warm_trailing_apy(contract)
      warm_current_blended_apy(contract)
    end
  end

  private

  # Computes average net APY for each trailing window (7, 30, 90 days)
  # from weekly_contract_snapshots and writes to cache.
  def warm_trailing_apy(contract)
    Contract::TRAILING_APY_WINDOWS.each do |days|
      value = contract.send(:compute_average_apy, days:)
      ApyCache.write(
        Contract.average_apy_cache_key(contract.id, days),
        value,
        expires_in: Contract::TRAILING_APY_CACHE_TTL
      )
    end
  end

  # Fetches live APY from each yield provider (Aave, Spark, Hodl),
  # blends them by allocation weight, and caches the full result.
  # Contract#current_apy and #provider_allocations_with_current_apy
  # read from this cache to avoid external HTTP in the request path.
  def warm_current_blended_apy(contract)
    result = TrailingApy::YieldBlender.call(
      contract:,
      asset: contract.underlying_asset,
      current: true
    )
    return unless result.success?

    ApyCache.write(
      Contract.current_blended_apy_cache_key(contract.id),
      { net_apy: result.net_apy, gross_apy: result.gross_apy,
        provider_apys: result.provider_apys, fee_pct: result.fee_pct },
      expires_in: Contract::TRAILING_APY_CACHE_TTL
    )
  end
end
