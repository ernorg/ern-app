# frozen_string_literal: true

module TrailingApy
  # Fetches yield and price data for a single week and persists it as a
  # WeeklyContractSnapshot. Called by the computation job each Monday;
  # historical weeks are populated via the backfill maintenance task.
  class CollectWeeklySnapshot < ServiceBase
    ASSET_PRICE_PROVIDERS = {
      "BTC" => TrailingApy::AssetPriceProviders::Btc
    }.freeze

    def initialize(contract:, week_start:)
      @contract = contract
      @week_start = week_start.beginning_of_week(:monday)
    end

    def call
      week_end = @week_start + 6.days

      blend_result = YieldBlender.call(
        contract: @contract,
        asset: @contract.underlying_asset,
        from_date: @week_start,
        to_date: week_end
      )

      week_entry = blend_result.weeks.find { |w| w[:week_start] == @week_start }
      return failure(error: "No yield data for week #{@week_start}") unless week_entry

      price_provider = resolve_price_provider(@contract.counterparty_asset)
      weekly_prices = price_provider.weekly_prices(from_date: @week_start, to_date: week_end)
      price_entry = weekly_prices.find { |w| w[:week_start] == @week_start }
      return failure(error: "No price data for week #{@week_start}") unless price_entry

      snapshot = WeeklyContractSnapshot.find_or_initialize_by(
        contract: @contract,
        week_start: @week_start
      )

      snapshot.assign_attributes(
        blended_apy: week_entry[:apy],
        counterparty_asset_price: price_entry[:price],
        provider_apys: week_entry[:provider_apys].map do |p|
          h = { "provider" => p[:provider], "apy" => p[:apy].to_f }
          h["provider_label"] = p[:provider_label] if p[:provider_label].present?
          h
        end,
        provider_allocations: week_entry[:allocations]
      )

      snapshot.save!
      success(snapshot:)
    rescue StandardError => e
      failure(error: "CollectWeeklySnapshot failed for contract #{@contract.id}, week #{@week_start}: #{e.message}")
    end

    private

    def resolve_price_provider(asset)
      klass = ASSET_PRICE_PROVIDERS[asset.upcase]
      raise ArgumentError, "No price provider for counterparty asset: #{asset}" unless klass

      klass.new
    end
  end
end
