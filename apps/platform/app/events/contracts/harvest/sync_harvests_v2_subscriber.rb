# frozen_string_literal: true

module Contracts
  module Harvest
    class SyncHarvestsV2Subscriber < BaseSubscriber
      subscribe_to "contract.harvest_v2" do |event|
        contract_event = event[:contract_event]
        underlying_yield = event[:underlying_yield]
        reward_bought = event[:reward_bought]
        fee_taken = event[:fee_taken]
        stream_duration = event[:stream_duration]

        result = SyncHarvestsV2Service.call(
          contract_event,
          underlying_yield,
          reward_bought,
          fee_taken,
          stream_duration
        )

        if result.success?
          Rails.logger.info "[SyncHarvestsV2Subscriber] Synced harvest #{contract_event.transaction_hash}"
        else
          Rails.logger.error "[SyncHarvestsV2Subscriber] Failed: #{result.error}"
        end
      end
    end
  end
end
