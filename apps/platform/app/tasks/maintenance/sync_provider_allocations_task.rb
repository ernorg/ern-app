# frozen_string_literal: true

module Maintenance
  # Reads current provider allocations from chain for all V2 contracts
  # and creates ProviderAllocationSnapshot records.
  #
  # Run once after deploying V2 support, or whenever snapshots need
  # refreshing from on-chain state.
  class SyncProviderAllocationsTask < MaintenanceTasks::Task
    no_collection

    def process
      contracts = Contract.where(contract_version: 2)
      Rails.logger.info("[SyncProviderAllocations] Found #{contracts.count} V2 contract(s)")

      contracts.find_each do |contract|
        address = Contract.safe_address(contract)
        unless address
          Rails.logger.info("[SyncProviderAllocations] Skipping #{contract.name} (no address)")
          next
        end

        result = SyncProviderAllocationsService.call(contract)
        if result.success? && (snapshot = result.snapshot)
          Rails.logger.info(
            "[SyncProviderAllocations] #{contract.name}: " \
            "#{snapshot.allocations.map { |a| "#{a['provider']} #{a['weight_bps']}bps" }.join(', ')}"
          )
        elsif result.failed?
          Rails.logger.error("[SyncProviderAllocations] #{contract.name}: #{result.error}")
        else
          Rails.logger.info("[SyncProviderAllocations] #{contract.name}: no providers found on-chain")
        end
      rescue StandardError => e
        Rails.logger.error("[SyncProviderAllocations] #{contract.name}: #{e.message}")
      end
    end
  end
end
