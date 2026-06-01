# frozen_string_literal: true

# Subscriber for updating total assets on deposit events
module Contracts
  module Deposit
    class UpdateContractTotalAssetsSubscriber < BaseSubscriber
      subscribe_to "contract.deposit" do |event|
        contract_event = event[:contract_event]
        contract = Contract.find_by_address(contract_event.contract_address)

        next unless contract

        Rails.logger.info "[UpdateContractTotalAssetsSubscriber] Updating total assets for deposit on #{contract.name}"

        ContractCacheUpdateJob.perform_later(contract)
      end
    end
  end
end
