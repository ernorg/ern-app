# frozen_string_literal: true

module PublicApi
  class QueryTrailingApy < ServiceBase
    LOOKBACK_WINDOWS = [1, 5, 10].freeze

    def initialize(contract: nil, lookback_years: nil)
      @contracts = contract ? [contract] : Contract.active.to_a
      @windows = lookback_years ? [lookback_years] : LOOKBACK_WINDOWS
    end

    def call
      entries = @contracts.map { |c| compute_for_contract(c) }
      success(contracts: entries, computed_at: Time.current)
    end

    private

    def compute_for_contract(contract)
      results = []
      errors = []

      @windows.each do |years|
        result = TrailingApy::Calculator.call(contract:, lookback_years: years)
        if result.success?
          results << result.snapshot_data
        else
          errors << { lookback_years: years, error: result.error }
        end
      end

      { contract:, windows: results, errors: }
    end
  end
end
