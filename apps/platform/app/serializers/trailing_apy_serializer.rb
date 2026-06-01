# frozen_string_literal: true

class TrailingApySerializer
  # @param entries [Array<Hash>] the :contracts array from PublicApi::QueryTrailingApy result
  #   each entry: { contract:, windows: [snapshot_data, ...], errors: [...] }
  # @param computed_at [Time] timestamp from the service result
  def self.call(entries, computed_at: Time.current)
    entries.map do |entry|
      contract = entry[:contract]
      {
        contract: {
          slug: contract.slug,
          name: contract.name,
          underlying_asset: contract.underlying_asset,
          counterparty_asset: contract.counterparty_asset,
          version: contract.contract_version
        },
        windows: entry[:windows].sort_by { |w| w[:lookback_years] }.map do |w|
          {
            lookback_years: w[:lookback_years],
            annualized_apy: w[:annualized_apy].to_f.round(2),
            total_return_pct: w[:total_return_pct].to_f.round(2),
            counterparty_accumulated: w[:counterparty_accumulated]&.to_f&.round(6),
            counterparty_exit_price: w[:counterparty_exit_price]&.to_f&.round(2),
            avg_yield_rate: w[:avg_yield_rate]&.to_f&.round(4),
            fee_rate_bps: w[:fee_rate_bps]
          }
        end,
        computed_at: computed_at.iso8601
      }
    end
  end
end
