# frozen_string_literal: true

# Service object to update the last harvest timestamp for a contract
class UpdateLastHarvestAt < ServiceBase
  def initialize(contract_address)
    @contract_address = contract_address
  end

  def call
    contract = Contract.find_by_address(@contract_address)
    return failure(error: "Contract not found") unless contract

    contract.update!(last_harvest_at: Time.current)
    Rails.logger.info "[UpdateLastHarvestAt] Updated last_harvest_at for #{@contract_address}: #{Time.current}"
    success(last_harvest_at: contract.last_harvest_at)
  end
end
