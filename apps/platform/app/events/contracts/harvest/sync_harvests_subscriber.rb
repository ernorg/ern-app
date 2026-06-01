# frozen_string_literal: true

# Subscriber for calculating harvest details and wallet snapshots on harvest events
module Contracts
  module Harvest
    class SyncHarvestsSubscriber < BaseSubscriber
      subscribe_to "contract.harvest" do |event|
        contract_event = event[:contract_event]
        underlying_yield = event[:underlying_yield]
        reward_bought = event[:reward_bought]
        fee_taken = event[:fee_taken]
        cumulative_reward_per_share = event[:cumulative_reward_per_share]

        result = SyncHarvestsService.call(
          contract_event,
          underlying_yield,
          reward_bought,
          fee_taken,
          cumulative_reward_per_share
        )

        if result.success?
          CalculateReferralRewardsService.call(result.harvest)
          Rails.logger.info "[SyncHarvestsSubscriber] Successfully synced harvest details for transaction #{contract_event.transaction_hash}"
        else
          Rails.logger.error "[SyncHarvestsSubscriber] Failed to sync harvest details: #{result.error}"
        end
      end
    end
  end
end
