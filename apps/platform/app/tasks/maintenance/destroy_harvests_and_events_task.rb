# frozen_string_literal: true

module Maintenance
  class DestroyHarvestsAndEventsTask < MaintenanceTasks::Task
    no_collection

    def process
      ActiveRecord::Base.transaction do
        harvests_count = Harvest.count
        claims_count = Claim.count
        events_count = ContractEvent.count

        Harvest.destroy_all
        Claim.destroy_all
        ContractEvent.destroy_all
        Contract.all.each do |contract|
          contract.update!(last_indexed_block: 0, last_polled_at: nil)
        end

        Rails.logger.info(
          "[DestroyHarvestsAndEventsTask] Destroyed #{harvests_count} harvests, #{claims_count} claims, and #{events_count} contract events"
        )
      end
    end
  end
end
