# frozen_string_literal: true

require "test_helper"

class Api::Public::V1::ContractsControllerGrowthCurveTest < ActionDispatch::IntegrationTest
  def setup
    @contract = contracts(:usdc_contract)
    @yearly_snapshot_data = {
      contract_id: @contract.id,
      lookback_years: 5,
      annualized_apy: 12.34,
      total_return_pct: 78.9,
      counterparty_accumulated: 0.123456,
      counterparty_exit_price: BigDecimal("67500"),
      avg_yield_rate: 0.045,
      fee_rate_bps: 1000,
      computed_at: Time.current,
      computation_week: Date.current.beginning_of_week(:monday),
      computation_inputs: {
        from_date: 5.years.ago.to_date.iso8601,
        to_date: Date.current.iso8601,
        weekly_yield_rates: [],
        weekly_asset_prices: [],
        exit_counterparty_price: 67500.0,
        cumulative_growth: [
          { year: 2021, portfolio_value: 10100.0, return_pct: 1.0, counterparty_accumulated: 0.002, avg_counterparty_price: 35000.0 },
          { year: 2022, portfolio_value: 10500.0, return_pct: 5.0, counterparty_accumulated: 0.008, avg_counterparty_price: 28000.0 },
          { year: 2023, portfolio_value: 11200.0, return_pct: 12.0, counterparty_accumulated: 0.018, avg_counterparty_price: 42000.0 }
        ]
      },
      metadata: {}
    }

    @monthly_snapshot_data = @yearly_snapshot_data.deep_dup.tap do |data|
      data[:computation_inputs][:cumulative_growth] = [
        { month: "2023-01", portfolio_value: 10050.0, return_pct: 0.5, counterparty_accumulated: 0.001, avg_counterparty_price: 23000.0 },
        { month: "2023-02", portfolio_value: 10120.0, return_pct: 1.2, counterparty_accumulated: 0.002, avg_counterparty_price: 24000.0 },
        { month: "2023-03", portfolio_value: 10200.0, return_pct: 2.0, counterparty_accumulated: 0.003, avg_counterparty_price: 25000.0 }
      ]
    end
  end

  test "GET growth_curve defaults to yearly granularity" do
    stub_calculator(@yearly_snapshot_data) do
      get growth_curve_api_public_v1_vault_path(slug: @contract.slug)
      assert_response :ok

      json = JSON.parse(response.body)
      assert_equal "year", json["granularity"]
      assert_equal 3, json["cumulative_growth"].size

      point = json["cumulative_growth"].first
      assert_equal 2021, point["year"]
      assert_nil point["month"]
      assert_equal 10100.0, point["portfolio_value"]
    end
  end

  test "GET growth_curve with granularity=year returns yearly points" do
    stub_calculator(@yearly_snapshot_data) do
      get growth_curve_api_public_v1_vault_path(slug: @contract.slug), params: { granularity: "year" }
      assert_response :ok

      json = JSON.parse(response.body)
      assert_equal "year", json["granularity"]
      assert json["cumulative_growth"].all? { |p| p.key?("year") }
    end
  end

  test "GET growth_curve with granularity=month returns monthly points" do
    stub_calculator(@monthly_snapshot_data) do
      get growth_curve_api_public_v1_vault_path(slug: @contract.slug), params: { granularity: "month" }
      assert_response :ok

      json = JSON.parse(response.body)
      assert_equal "month", json["granularity"]
      assert_equal 3, json["cumulative_growth"].size

      point = json["cumulative_growth"].first
      assert_equal "2023-01", point["month"]
      assert_nil point["year"]
      assert_equal 10050.0, point["portfolio_value"]
    end
  end

  test "GET growth_curve with invalid granularity returns 400" do
    get growth_curve_api_public_v1_vault_path(slug: @contract.slug), params: { granularity: "week" }
    assert_response :bad_request

    json = JSON.parse(response.body)
    assert json["error"].present?
  end

  test "GET growth_curve scales values by initial_deposit" do
    stub_calculator(@yearly_snapshot_data) do
      get growth_curve_api_public_v1_vault_path(slug: @contract.slug), params: { initial_deposit: "20000" }
      assert_response :ok

      json = JSON.parse(response.body)
      assert_equal 20000.0, json["initial_deposit"]

      point = json["cumulative_growth"].first
      assert_equal 20200.0, point["portfolio_value"]
    end
  end

  test "GET growth_curve returns 404 for unknown slug" do
    get growth_curve_api_public_v1_vault_path(slug: "nonexistent")
    assert_response :not_found
  end

  test "GET growth_curve returns 400 for invalid lookback_years" do
    get growth_curve_api_public_v1_vault_path(slug: @contract.slug), params: { lookback_years: 15 }
    assert_response :bad_request
  end

  test "GET growth_curve returns 422 when calculator fails" do
    failed_result = ServiceBase::Result.new(success: false, error: "Insufficient data")
    stub_calculator_with(failed_result) do
      get growth_curve_api_public_v1_vault_path(slug: @contract.slug)
      assert_response :unprocessable_entity

      json = JSON.parse(response.body)
      assert_equal "Insufficient data", json["error"]
    end
  end

  test "GET growth_curve includes response metadata" do
    stub_calculator(@yearly_snapshot_data) do
      get growth_curve_api_public_v1_vault_path(slug: @contract.slug)
      assert_response :ok

      json = JSON.parse(response.body)
      assert_equal @contract.slug, json["vault"]["slug"]
      assert_equal @contract.name, json["vault"]["name"]
      assert_equal 5, json["lookback_years"]
      assert_equal 10000.0, json["initial_deposit"]
      assert_equal 67500.0, json["exit_price"]
      assert json["reference_date"].present?
    end
  end

  private

  def stub_calculator(snapshot_data, &block)
    result = ServiceBase::Result.new(success: true, snapshot_data:)
    stub_calculator_with(result, &block)
  end

  def stub_calculator_with(result)
    TrailingApy::Calculator.define_singleton_method(:call) { |**_| result }
    yield
  ensure
    TrailingApy::Calculator.singleton_class.remove_method(:call)
  end
end
