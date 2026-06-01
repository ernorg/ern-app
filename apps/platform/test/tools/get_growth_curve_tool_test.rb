# frozen_string_literal: true

require "test_helper"

class GetGrowthCurveToolTest < ActiveSupport::TestCase
  def setup
    @contract = contracts(:usdc_contract)
    @yearly_snapshot_data = {
      contract_id: @contract.id,
      counterparty_exit_price: BigDecimal("67500"),
      computation_inputs: {
        cumulative_growth: [
          { year: 2021, portfolio_value: 10100.0, return_pct: 1.0, counterparty_accumulated: 0.002, avg_counterparty_price: 35000.0 },
          { year: 2022, portfolio_value: 10500.0, return_pct: 5.0, counterparty_accumulated: 0.008, avg_counterparty_price: 28000.0 }
        ]
      }
    }

    @monthly_snapshot_data = {
      contract_id: @contract.id,
      counterparty_exit_price: BigDecimal("67500"),
      computation_inputs: {
        cumulative_growth: [
          { month: "2023-01", portfolio_value: 10050.0, return_pct: 0.5, counterparty_accumulated: 0.001, avg_counterparty_price: 23000.0 },
          { month: "2023-02", portfolio_value: 10120.0, return_pct: 1.2, counterparty_accumulated: 0.002, avg_counterparty_price: 24000.0 }
        ]
      }
    }
  end

  test "returns yearly growth curve by default" do
    stub_calculator(@yearly_snapshot_data) do
      result = JSON.parse(GetGrowthCurveTool.new.call(vault: @contract.slug))

      assert_nil result["error"]
      assert_equal @contract.slug, result["vault"]["slug"]
      assert_equal "year", result["granularity"]
      assert_equal 2, result["cumulative_growth"].size
      assert_equal 2021, result["cumulative_growth"].first["year"]
    end
  end

  test "returns monthly growth curve when granularity is month" do
    stub_calculator(@monthly_snapshot_data) do
      result = JSON.parse(GetGrowthCurveTool.new.call(vault: @contract.slug, granularity: "month"))

      assert_equal "month", result["granularity"]
      assert_equal 2, result["cumulative_growth"].size
      assert_equal "2023-01", result["cumulative_growth"].first["month"]
      assert_nil result["cumulative_growth"].first["year"]
    end
  end

  test "returns error for invalid granularity" do
    result = JSON.parse(GetGrowthCurveTool.new.call(vault: @contract.slug, granularity: "week"))
    assert_equal "granularity must be 'year' or 'month'", result["error"]
  end

  test "returns error for invalid lookback_years" do
    result = JSON.parse(GetGrowthCurveTool.new.call(vault: @contract.slug, lookback_years: 15))
    assert_equal "lookback_years must be between 1 and 10", result["error"]
  end

  test "returns error for non-positive initial_deposit" do
    result = JSON.parse(GetGrowthCurveTool.new.call(vault: @contract.slug, initial_deposit: 0.0))
    assert_equal "initial_deposit must be greater than 0", result["error"]
  end

  test "returns error for unknown vault" do
    result = JSON.parse(GetGrowthCurveTool.new.call(vault: "nonexistent"))
    assert_equal "Vault not found", result["error"]
  end

  test "scales values by initial_deposit" do
    stub_calculator(@yearly_snapshot_data) do
      result = JSON.parse(GetGrowthCurveTool.new.call(vault: @contract.slug, initial_deposit: 20_000.0))

      point = result["cumulative_growth"].first
      assert_equal 20200.0, point["portfolio_value"]
    end
  end

  test "returns error when calculator fails" do
    failed_result = ServiceBase::Result.new(success: false, error: "Insufficient data")
    stub_calculator_with(failed_result) do
      result = JSON.parse(GetGrowthCurveTool.new.call(vault: @contract.slug))
      assert_equal "Insufficient data", result["error"]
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
