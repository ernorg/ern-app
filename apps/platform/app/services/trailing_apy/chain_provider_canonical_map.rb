# frozen_string_literal: true

module TrailingApy
  # Maps on-chain provider identifiers (e.g. `IProvider.name()`) to canonical slugs.
  # Sync stores both `provider` (canonical, for YieldBlender) and `provider_label` (wire string).
  #
  # Keys must match the string returned from chain after `.to_s.strip` (exact match).
  # Unlisted values are stored unchanged (e.g. raw address fallback when `name()` is blank).
  #
  # On-chain names come from `IProvider.name()` in contracts/v2 (see AaveV3Provider, SparkProvider,
  # HodlProvider, MockProvider). `ERC4626Provider` uses a constructor `name_`; add those per deployment.
  module ChainProviderCanonicalMap
    CHAIN_TO_CANONICAL = {
      "aave" => "aave",
      "spark" => "spark",
      "hodl" => "hodl",
      "Ern Provider - AaveV3" => "aave",
      "Ern Provider - Spark" => "spark",
      "Reserve Provider" => "hodl",
      # Dev.s.sol: two MockProvider instances — YieldBlender has no "mock"; use aave APY for local dev.
      "Ern Provider - Mock" => "aave"
    }.freeze

    def self.canonical_for(chain_label)
      return chain_label if chain_label.blank?

      key = chain_label.to_s.strip
      CHAIN_TO_CANONICAL.fetch(key) { key }
    end
  end
end
