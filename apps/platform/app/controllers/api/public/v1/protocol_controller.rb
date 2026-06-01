# frozen_string_literal: true

module Api
  module Public
    module V1
      class ProtocolController < BaseController
        # GET /api/public/v1/protocol
        # Returns a high-level overview of the ERN protocol: TVL, fee structure, current APY rates, and a summary of all active vaults.
        def show
          contracts = Contract.active.to_a
          total_tvl = contracts.sum(&:total_assets_usd)
          fee_pct = Config.get_int("yield_fee_percentage", default: 10)

          # V1 only — when V2 multi-provider contracts ship, aggregate APY across all active providers
          apy_result = AaveApyService.call
          current_apy = apy_result.success? ? { rates: apy_result.apy_data, last_updated: apy_result.last_updated } : nil

          render json: {
            protocol: {
              name: "ERN Protocol",
              strategy: "Principal Protected Long Term DCA",
              total_tvl_usd: total_tvl,
              vaults_count: contracts.size,
              fee_structure: {
                harvest_fee_pct: fee_pct,
                description: "#{fee_pct}% of yield is taken as protocol fee before DCA"
              },
              current_apy:,
              vaults: ContractSerializer.render_as_hash(contracts)
            }
          }
        end
      end
    end
  end
end
