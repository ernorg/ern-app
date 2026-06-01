# frozen_string_literal: true

class GetProtocolOverviewTool < ApplicationTool
  description "Get ERN Protocol overview including total TVL across all vaults, number of vaults, fee structure, current live Aave supply APY (gross and net), and vault breakdown."

  def call
    contracts = Contract.active.to_a
    total_tvl = contracts.sum(&:total_assets_usd)
    fee_pct = Config.get_int("yield_fee_percentage", default: 10)

    apy_result = AaveApyService.call
    current_apy = apy_result.success? ? { rates: apy_result.apy_data, last_updated: apy_result.last_updated } : nil

    {
      name: "ERN Protocol",
      strategy: "Principal Protected Long Term DCA",
      total_tvl_usd: total_tvl,
      vaults_count: contracts.size,
      harvest_fee_pct: fee_pct,
      current_apy:,
      vaults: ContractSerializer.render_as_hash(contracts)
    }.to_json
  end
end
