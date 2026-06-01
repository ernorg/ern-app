# frozen_string_literal: true

module TrailingApy
  # Simulates the ERN weekly DCA strategy:
  # - Principal earns yield from lending protocols
  # - Net yield (after fees) is used to buy the counterparty asset weekly
  # - Accumulated asset is valued at the supplied exit price for total return
  class WeeklyDcaSimulator < ServiceBase
    WEEKS_PER_YEAR = BigDecimal("52")

    # @param weekly_yield_rates [Array<Hash>] [{ week_start:, apy: BigDecimal }, ...]
    # @param weekly_asset_prices [Array<Hash>] [{ week_start:, price: BigDecimal }, ...]
    # @param fee_rate_bps [Integer] protocol fee in basis points (e.g. 1000 = 10%)
    # @param exit_price [BigDecimal] price used to value accumulated asset
    # @param initial_deposit [BigDecimal] starting amount in USD
    # @param years [Numeric] lookback period in years (for annualization)
    def initialize(weekly_yield_rates:, weekly_asset_prices:, fee_rate_bps:, exit_price:, initial_deposit: BigDecimal("10000"), years:)
      @weekly_yield_rates = weekly_yield_rates
      @weekly_asset_prices = weekly_asset_prices.index_by { |p| p[:week_start] }
      @fee_rate_bps = fee_rate_bps
      @exit_price = exit_price
      @initial_deposit = initial_deposit
      @years = BigDecimal(years.to_s)
    end

    def call
      accumulated_asset = BigDecimal("0")
      total_yield_rate = BigDecimal("0")
      weeks_count = 0
      year_boundary_assets = []
      month_boundary_assets = []
      current_year = nil
      current_month_key = nil
      year_prices = []
      month_prices = []

      @weekly_yield_rates.each do |week_data|
        week = week_data[:week_start]
        apy = week_data[:apy]
        price_data = @weekly_asset_prices[week]
        next unless price_data && price_data[:price] > 0

        year = week.year
        month_key = [year, week.month]

        if current_year && year != current_year
          avg = year_prices.any? ? year_prices.sum / year_prices.size : BigDecimal("0")
          year_boundary_assets << { year: current_year, accumulated: accumulated_asset, avg_price: avg }
          year_prices = []
        end
        current_year = year

        if current_month_key && month_key != current_month_key
          avg = month_prices.any? ? month_prices.sum / month_prices.size : BigDecimal("0")
          label = format("%04d-%02d", current_month_key[0], current_month_key[1])
          month_boundary_assets << { month: label, accumulated: accumulated_asset, avg_price: avg }
          month_prices = []
        end
        current_month_key = month_key

        year_prices << price_data[:price]
        month_prices << price_data[:price]

        weekly_yield = @initial_deposit * apy / WEEKS_PER_YEAR
        gross_asset = weekly_yield / price_data[:price]
        protocol_fee = gross_asset * @fee_rate_bps / BigDecimal("10000")
        asset_bought = gross_asset - protocol_fee
        accumulated_asset += asset_bought
        total_yield_rate += apy
        weeks_count += 1
      end

      if current_year
        avg = year_prices.any? ? year_prices.sum / year_prices.size : BigDecimal("0")
        year_boundary_assets << { year: current_year, accumulated: accumulated_asset, avg_price: avg }
      end

      if current_month_key
        avg = month_prices.any? ? month_prices.sum / month_prices.size : BigDecimal("0")
        label = format("%04d-%02d", current_month_key[0], current_month_key[1])
        month_boundary_assets << { month: label, accumulated: accumulated_asset, avg_price: avg }
      end

      yearly_snapshots = year_boundary_assets.map do |entry|
        build_yearly_snapshot(entry[:year], entry[:accumulated], entry[:avg_price])
      end

      monthly_snapshots = month_boundary_assets.map do |entry|
        build_monthly_snapshot(entry[:month], entry[:accumulated], entry[:avg_price])
      end

      total_value = @initial_deposit + (accumulated_asset * @exit_price)
      total_return_pct = ((total_value - @initial_deposit) / @initial_deposit) * 100
      avg_yield_rate = weeks_count > 0 ? total_yield_rate / weeks_count : BigDecimal("0")

      annualized_apy = if @years > 0 && total_value > 0
                         ((total_value / @initial_deposit) ** (BigDecimal("1") / @years) - 1) * 100
      else
                         BigDecimal("0")
      end

      success(
        total_value:,
        total_return_pct:,
        annualized_apy:,
        counterparty_accumulated: accumulated_asset,
        avg_yield_rate:,
        weeks_simulated: weeks_count,
        yearly_snapshots:,
        monthly_snapshots:
      )
    end

    private

    def build_yearly_snapshot(year, accumulated_asset, avg_price)
      portfolio_value = @initial_deposit + (accumulated_asset * @exit_price)
      return_pct = ((portfolio_value - @initial_deposit) / @initial_deposit) * 100

      {
        year:,
        portfolio_value:,
        return_pct:,
        counterparty_accumulated: accumulated_asset,
        avg_counterparty_price: avg_price
      }
    end

    def build_monthly_snapshot(month, accumulated_asset, avg_price)
      portfolio_value = @initial_deposit + (accumulated_asset * @exit_price)
      return_pct = ((portfolio_value - @initial_deposit) / @initial_deposit) * 100

      {
        month:,
        portfolio_value:,
        return_pct:,
        counterparty_accumulated: accumulated_asset,
        avg_counterparty_price: avg_price
      }
    end
  end
end
