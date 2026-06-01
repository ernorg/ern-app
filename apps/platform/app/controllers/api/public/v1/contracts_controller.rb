# frozen_string_literal: true

module Api
  module Public
    module V1
      class ContractsController < BaseController
        # GET /api/public/v1/vaults
        # Returns a serialized list of all active vaults.
        def index
          contracts = Contract.active
          render json: ContractSerializer.render_as_hash(contracts, current_apy_by_contract: precomputed_apy_map(contracts))
        end

        # GET /api/public/v1/vaults/:slug
        # Returns full details for a single vault, including provider allocation history and trailing APY windows.
        def show
          contract = Contract.active.find_by!(slug: params[:slug])
          data = ContractSerializer.render_as_hash(contract, view: :detailed)

          apy_result = ::PublicApi::QueryTrailingApy.call(contract:)
          if apy_result.success?
            serialized = TrailingApySerializer.call(apy_result.contracts, computed_at: apy_result.computed_at).first
            data[:trailing_apy] = serialized ? serialized[:windows] : []
          else
            data[:trailing_apy] = []
          end

          render json: data
        end

        # GET /api/public/v1/vaults/:slug/growth_curve?lookback_years=5&initial_deposit=10000&reference_date=2025-01-01&granularity=year
        # Returns cumulative portfolio values from a DCA simulation (year or month granularity).
        # reference_date: the date to look back from; BTC is valued at this date's price. Defaults to today.
        def growth_curve
          contract = Contract.active.find_by!(slug: params[:slug])
          lookback_years = Integer(params.fetch(:lookback_years, 5))
          raise ArgumentError, "lookback_years must be between 1 and 10" unless (1..10).cover?(lookback_years)
          initial_deposit = BigDecimal(params.fetch(:initial_deposit, "10000"))
          raise ArgumentError, "initial_deposit must be greater than 0" unless initial_deposit > 0
          reference_date = params[:reference_date] ? Date.parse(params[:reference_date]) : nil
          granularity = params.fetch(:granularity, "year")
          raise ArgumentError, "granularity must be 'year' or 'month'" unless %w[year month].include?(granularity)

          result = TrailingApy::Calculator.call(contract:, lookback_years:, reference_date:, granularity:)
          return render json: { error: result.error }, status: :unprocessable_entity if result.failed?

          base_deposit = BigDecimal("10000")
          scale = initial_deposit / base_deposit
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

          render json: {
            vault: { slug: contract.slug, name: contract.name },
            lookback_years:,
            granularity:,
            initial_deposit: initial_deposit.to_f,
            reference_date: (reference_date || Date.current).iso8601,
            exit_price: result.snapshot_data[:counterparty_exit_price].to_f.round(2),
            cumulative_growth: points
          }
        end

        private

        # Precompute blended APY per contract to avoid duplicate API calls during serialization.
        def precomputed_apy_map(contracts)
          contracts.each_with_object({}) do |contract, map|
            result = TrailingApy::YieldBlender.call(contract:, asset: contract.underlying_asset, current: true)
            map[contract.id] = result.net_apy if result.success?
          end
        end
      end
    end
  end
end
