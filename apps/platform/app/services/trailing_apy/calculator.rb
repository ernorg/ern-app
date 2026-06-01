# frozen_string_literal: true

module TrailingApy
  # Computes the trailing APY for a contract over a given lookback period.
  #
  # Reads persisted WeeklyContractSnapshot rows (blended yield + asset price)
  # for the lookback window, then runs WeeklyDcaSimulator over them. Only the
  # current spot price is fetched live; all historical data comes from the DB.
  class Calculator < ServiceBase
    ASSET_PRICE_PROVIDERS = {
      "BTC" => TrailingApy::AssetPriceProviders::Btc
    }.freeze

    VALID_GRANULARITIES = %w[year month].freeze

    # @param contract [Contract]
    # @param lookback_years [Integer]
    # @param reference_date [Date, nil] date to look back from and whose BTC price is used as exit price.
    #   Defaults to today (current price fetched live).
    # @param granularity [String] "year" or "month" — controls cumulative_growth resolution.
    def initialize(contract:, lookback_years:, reference_date: nil, granularity: "year")
      @contract = contract
      @lookback_years = lookback_years
      @reference_date = reference_date || Date.current
      @granularity = VALID_GRANULARITIES.include?(granularity) ? granularity : "year"
    end

    def call
      to_date = @reference_date
      from_date = to_date - @lookback_years.years

      snapshots = WeeklyContractSnapshot.for_range(@contract, from_date, to_date)

      weekly_yield_rates = snapshots.map { |s| { week_start: s.week_start, apy: s.blended_apy } }
      weekly_asset_prices = snapshots.map { |s| { week_start: s.week_start, price: s.counterparty_asset_price } }

      exit_price = resolve_exit_price(weekly_asset_prices)

      fee_rate_bps = Config.get_int("yield_fee_percentage", default: 10) * 100

      actual_years = (to_date - from_date).to_f / 365.25

      result = WeeklyDcaSimulator.call(
        weekly_yield_rates:,
        weekly_asset_prices:,
        fee_rate_bps:,
        exit_price:,
        years: actual_years
      )

      snapshot_data = {
        contract_id: @contract.id,
        lookback_years: @lookback_years,
        annualized_apy: result.annualized_apy,
        total_return_pct: result.total_return_pct,
        counterparty_accumulated: result.counterparty_accumulated,
        counterparty_exit_price: exit_price,
        avg_yield_rate: result.avg_yield_rate,
        fee_rate_bps:,
        computed_at: Time.current,
        computation_week: to_date.beginning_of_week(:monday),
        computation_inputs: build_computation_inputs(
          snapshots:, exit_price:, from_date:, to_date:,
          yearly_snapshots: result.yearly_snapshots,
          monthly_snapshots: result.monthly_snapshots
        ),
        metadata: {
          current_provider_allocations: @contract.provider_allocations,
          allocation_changes_count: @contract.provider_allocation_snapshots.count,
          counterparty_asset: @contract.counterparty_asset,
          weeks_simulated: result.weeks_simulated,
          contract_version: @contract.contract_version,
          weekly_snapshots_count: snapshots.size
        }
      }

      success(snapshot_data:)
    rescue StandardError => e
      failure(error: "TrailingApy computation failed for contract #{@contract.id} (#{@lookback_years}y): #{e.message}")
    end

    private

    # When reference_date is today, fetch live price. Otherwise use the closest
    # weekly snapshot price to the reference date.
    def resolve_exit_price(weekly_asset_prices)
      if @reference_date == Date.current
        price_provider = resolve_price_provider(@contract.counterparty_asset)
        price_provider.current_price
      else
        closest = weekly_asset_prices.min_by { |p| (p[:week_start] - @reference_date).abs }
        raise ArgumentError, "No price data available for reference_date #{@reference_date}" unless closest

        closest[:price]
      end
    end

    def resolve_price_provider(asset)
      klass = ASSET_PRICE_PROVIDERS[asset.upcase]
      raise ArgumentError, "No price provider for counterparty asset: #{asset}" unless klass

      klass.new
    end

    def build_computation_inputs(snapshots:, exit_price:, from_date:, to_date:, yearly_snapshots:, monthly_snapshots:)
      growth_snapshots = if @granularity == "month"
                           monthly_snapshots.map { |s| serialize_monthly_snapshot(s) }
      else
                           yearly_snapshots.map { |s| serialize_yearly_snapshot(s) }
      end

      {
        from_date: from_date.iso8601,
        to_date: to_date.iso8601,
        weekly_yield_rates: snapshots.map { |s| { week: s.week_start.iso8601, apy: s.blended_apy.to_f.round(6) } },
        weekly_asset_prices: snapshots.map { |s| { week: s.week_start.iso8601, price: s.counterparty_asset_price.to_f.round(2) } },
        exit_counterparty_price: exit_price.to_f.round(2),
        cumulative_growth: growth_snapshots
      }
    end

    def serialize_yearly_snapshot(snapshot)
      {
        year: snapshot[:year],
        portfolio_value: snapshot[:portfolio_value].to_f.round(2),
        return_pct: snapshot[:return_pct].to_f.round(2),
        counterparty_accumulated: snapshot[:counterparty_accumulated].to_f.round(6),
        avg_counterparty_price: snapshot[:avg_counterparty_price].to_f.round(2)
      }
    end

    def serialize_monthly_snapshot(snapshot)
      {
        month: snapshot[:month],
        portfolio_value: snapshot[:portfolio_value].to_f.round(2),
        return_pct: snapshot[:return_pct].to_f.round(2),
        counterparty_accumulated: snapshot[:counterparty_accumulated].to_f.round(6),
        avg_counterparty_price: snapshot[:avg_counterparty_price].to_f.round(2)
      }
    end
  end
end
