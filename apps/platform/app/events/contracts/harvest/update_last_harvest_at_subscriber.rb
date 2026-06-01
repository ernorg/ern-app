# frozen_string_literal: true

# Subscriber for updating last harvest timestamp on harvest events
module Contracts
  module Harvest
    class UpdateLastHarvestAtSubscriber < BaseSubscriber
      subscribe_to "contract.harvest" do |event|
        contract_event = event[:contract_event]

        Rails.logger.info "[UpdateLastHarvestAtSubscriber] Updating last harvest timestamp for contract #{contract_event.contract_address}"

        UpdateLastHarvestAt.call(contract_event.contract_address)
      end

      subscribe_to "contract.harvest_v2" do |event|
        contract_event = event[:contract_event]

        Rails.logger.info "[UpdateLastHarvestAtSubscriber] Updating last harvest timestamp for contract #{contract_event.contract_address}"

        UpdateLastHarvestAt.call(contract_event.contract_address)
      end
    end
  end
end
