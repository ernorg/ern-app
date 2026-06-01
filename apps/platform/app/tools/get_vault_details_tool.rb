# frozen_string_literal: true

class GetVaultDetailsTool < ApplicationTool
  description "Get detailed information about a specific ERN Protocol vault by its slug or ID, including address, TVL, provider allocations, allocation history, and trailing backtested APY (1, 5, 10 year windows)."

  arguments do
    required(:vault).filled(:string).description("Vault slug (e.g. 'v1-ern-usdc')")
    optional(:lookback_years).filled(:integer).description("Filter trailing APY to a specific window: 1, 5, or 10 years (omit for all)")
  end

  def call(vault:, lookback_years: nil)
    record = Contract.active.find_by!(slug: vault)
    data = ContractSerializer.render_as_hash(record, view: :detailed)

    apy_result = PublicApi::QueryTrailingApy.call(contract: record, lookback_years:)
    if apy_result.success?
      trailing = TrailingApySerializer.call(apy_result.contracts, computed_at: apy_result.computed_at).first
      data[:trailing_apy] = trailing ? trailing[:windows] : []
      data[:trailing_apy_computed_at] = trailing[:computed_at] if trailing
    else
      data[:trailing_apy] = []
    end

    data.to_json
  rescue ActiveRecord::RecordNotFound
    { error: "Vault not found" }.to_json
  end
end
