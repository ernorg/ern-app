# frozen_string_literal: true

# Subscriber for updating total assets on withdraw events
module Contracts
  module Withdraw
    class UpdateContractTotalAssetsSubscriber < BaseSubscriber
      subscribe_to "contract.withdraw" do |event|
        contract_event = event[:contract_event]
        contract = Contract.find_by_address(contract_event.contract_address)

        next unless contract

        Rails.logger.info "[UpdateContractTotalAssetsSubscriber] Updating total assets for withdraw on #{contract.name}"

        ContractCacheUpdateJob.perform_later(contract)
      end
    end
  end
end
