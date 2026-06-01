# frozen_string_literal: true

# Job to sync reward allocations from the blockchain.
# Delegates to SyncRewardAllocationsService.
#
class SyncRewardAllocationsJob < ApplicationJob
  queue_as :default
  limits_concurrency to: 1, key: "sync_reward_allocations", on_conflict: :discard

  discard_on StandardError

  def perform
    result = SyncRewardAllocationsService.call

    if result.failed?
      Rails.logger.error "[SyncRewardAllocationsJob] Failed: #{result.error}"
      return
    end

    Rails.logger.info "[SyncRewardAllocationsJob] Completed: #{result.created} created, #{result.updated} updated"
  end
end
