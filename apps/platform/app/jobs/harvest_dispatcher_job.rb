# frozen_string_literal: true

# Scheduled job that dispatches harvest jobs for all active yield contracts.
# Runs frequently (every 10 minutes) but only dispatches if enough time has passed
# since the last harvest, based on the configurable harvest_interval_hours setting.
class HarvestDispatcherJob < ApplicationJob
  queue_as :default
  limits_concurrency to: 1, key: "harvest_dispatcher", on_conflict: :discard

  def perform(force: false)
    Rails.logger.info "[HarvestDispatcherJob] Checking harvest eligibility for all active contracts (force: #{force})"

    interval_hours = Config.get("harvest_interval_hours")&.to_i || 6
    contracts_dispatched = 0

    Contract.active.find_each do |contract|
      next unless force || should_attempt_harvest?(contract, interval_hours)

      if contract.contract_version == 2
        HarvestV2Job.perform_later(contract)
      else
        HarvestJob.perform_later(contract)
      end
      contracts_dispatched += 1
    end

    if contracts_dispatched > 0
      Rails.logger.info "[HarvestDispatcherJob] Dispatched #{contracts_dispatched} harvest jobs"
    else
      Rails.logger.debug "[HarvestDispatcherJob] No contracts eligible for harvest"
    end
  end

  private

  def should_attempt_harvest?(contract, interval_hours)
    return true if contract.last_harvest_at.nil?

    contract.last_harvest_at < interval_hours.hours.ago
  end
end
