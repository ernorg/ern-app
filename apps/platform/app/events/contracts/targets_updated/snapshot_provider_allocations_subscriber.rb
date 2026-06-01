# frozen_string_literal: true

module Contracts
  module TargetsUpdated
    class SnapshotProviderAllocationsSubscriber < BaseSubscriber
      subscribe_to "contract.targets_updated" do |event|
        contract_event = event[:contract_event]
        unless contract_event
          Rails.logger.error "[SnapshotProviderAllocationsSubscriber] Missing contract_event payload"
          next
        end
        contract = Contract.find_by_address(contract_event.contract_address)
        next unless contract

        effective_from = contract_event.block_timestamp || Time.current
        result = SyncProviderAllocationsService.call(contract, effective_from:)

        if result.success? && result.snapshot
          Rails.logger.info "[SnapshotProviderAllocationsSubscriber] Created snapshot for contract=#{contract.id}"
        elsif result.failed?
          Rails.logger.error "[SnapshotProviderAllocationsSubscriber] #{result.error}"
        end
      rescue StandardError => e
        Rails.logger.error "[SnapshotProviderAllocationsSubscriber] Failed: #{e.message}"
      end
    end
  end
end
