# frozen_string_literal: true

# Scheduled job that dispatches contract event poller jobs for all active contracts.
# Runs frequently (every 1 minute) but only dispatches if enough time has passed
# since the last poll, based on the configurable event_poller_interval_minutes setting.
class ContractEventPollerDispatcherJob < ApplicationJob
  queue_as :default
  limits_concurrency to: 1, key: "contract_event_poller_dispatcher", on_conflict: :discard

  def perform
    Rails.logger.info "[ContractEventPollerDispatcherJob] Checking polling eligibility for all active contracts"

    interval_minutes = Config.get_int("event_poller_interval_minutes", default: 5)
    contracts_dispatched = 0

    Contract.active.find_each do |contract|
      next unless should_poll?(contract, interval_minutes)

      ContractEventPollerJob.perform_later(contract)
      contracts_dispatched += 1
    end

    if contracts_dispatched > 0
      Rails.logger.info "[ContractEventPollerDispatcherJob] Dispatched #{contracts_dispatched} event poller jobs"
    else
      Rails.logger.debug "[ContractEventPollerDispatcherJob] No contracts eligible for polling"
    end
  end

  private

  def should_poll?(contract, interval_minutes)
    return true if contract.last_polled_at.nil?

    contract.last_polled_at < interval_minutes.minutes.ago
  end
end
