# frozen_string_literal: true

class GetVaultsTool < ApplicationTool
  description "List all active ERN Protocol vaults with their addresses, TVL, underlying asset, counterparty asset, version, and provider allocations."

  def call
    ContractSerializer.render(Contract.active)
  end
end
