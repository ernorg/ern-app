# frozen_string_literal: true

class GetGrowthCurveTool < ApplicationTool
  description "Get cumulative portfolio growth for a vault's DCA strategy. Returns portfolio values at each year or month boundary for a given lookback window, scaled to the requested initial deposit."

  arguments do
    required(:vault).filled(:string).description("Vault slug (e.g. 'v1-ern-usdc')")
    optional(:lookback_years).filled(:integer).description("Lookback window in years (1-10, default: 5)")
    optional(:initial_deposit).filled(:float).description("Initial deposit in USD (default: 10000)")
    optional(:reference_date).filled(:string).description("Date to look back from (YYYY-MM-DD). BTC is valued at this date's price. Defaults to today.")
    optional(:granularity).filled(:string).description("Data point granularity: 'year' or 'month' (default: 'year')")
  end

  def call(vault:, lookback_years: 5, initial_deposit: 10_000.0, reference_date: nil, granularity: "year")
    return { error: "lookback_years must be between 1 and 10" }.to_json unless (1..10).cover?(lookback_years)
    return { error: "initial_deposit must be greater than 0" }.to_json if initial_deposit <= 0
    return { error: "granularity must be 'year' or 'month'" }.to_json unless %w[year month].include?(granularity)

    record = Contract.active.find_by!(slug: vault)
    parsed_date = reference_date ? Date.iso8601(reference_date) : nil

    result = TrailingApy::Calculator.call(contract: record, lookback_years:, reference_date: parsed_date, granularity:)
    return { error: result.error }.to_json if result.failed?

    base_deposit = BigDecimal("10000")
    scale = BigDecimal(initial_deposit.to_s) / base_deposit
    period_key = granularity == "month" ? :month : :year

    points = result.snapshot_data[:computation_inputs][:cumulative_growth].map do |point|
      {
        period_key => point[period_key],
        portfolio_value: (BigDecimal(point[:portfolio_value].to_s) * scale).round(2).to_f,
        return_pct: point[:return_pct],
        counterparty_accumulated: (BigDecimal(point[:counterparty_accumulated].to_s) * scale).round(6).to_f,
        avg_counterparty_price: point[:avg_counterparty_price]
      }
    end

    {
      vault: { slug: record.slug, name: record.name },
      lookback_years:,
      granularity:,
      initial_deposit:,
      reference_date: (parsed_date || Date.current).iso8601,
      exit_price: result.snapshot_data[:counterparty_exit_price].to_f.round(2),
      cumulative_growth: points
    }.to_json
  rescue ActiveRecord::RecordNotFound
    { error: "Vault not found" }.to_json
  rescue ArgumentError
    { error: "reference_date must be YYYY-MM-DD" }.to_json
  end
end
