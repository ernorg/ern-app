# frozen_string_literal: true

# Weekly job that collects yield + price data for all active contracts.
#
# Fetches this week's yield and price from external APIs and stores
# a WeeklyContractSnapshot row per contract. Trailing APY is computed
# on-the-fly at query time from these stored rows.
#
# Runs every Monday at 4am (configured in config/recurring.yml).
class WeeklyContractSnapshotCollectionJob < ApplicationJob
  queue_as :default
  limits_concurrency to: 1, key: "weekly_contract_snapshot_collection", on_conflict: :discard

  def perform
    contracts = Contract.active
    current_week = Date.current.beginning_of_week(:monday)
    errors = []

    Rails.logger.info "[WeeklyContractSnapshotCollectionJob] Starting for week #{current_week}, #{contracts.count} active contracts"

    collected = collect_weekly_snapshots(contracts, current_week, errors)

    Rails.logger.info "[WeeklyContractSnapshotCollectionJob] Finished — collected: #{collected}, errors: #{errors.size}"
    if errors.any?
      Rails.logger.warn "[WeeklyContractSnapshotCollectionJob] Error details: #{errors.join('; ')}"
    end
  end

  private

  def collect_weekly_snapshots(contracts, current_week, errors)
    already_collected = WeeklyContractSnapshot
      .where(week_start: current_week)
      .pluck(:contract_id)
      .to_set

    collected = 0

    contracts.find_each do |contract|
      if already_collected.include?(contract.id)
        Rails.logger.debug "[WeeklyContractSnapshotCollectionJob] Weekly snapshot already collected for #{contract.slug}"
        next
      end

      result = TrailingApy::CollectWeeklySnapshot.call(contract:, week_start: current_week)

      if result.success?
        collected += 1
        Rails.logger.info "[WeeklyContractSnapshotCollectionJob] Collected weekly snapshot for #{contract.slug}"
      else
        errors << result.error
        Rails.logger.error "[WeeklyContractSnapshotCollectionJob] Failed to collect weekly snapshot for #{contract.slug}: #{result.error}"
      end
    end

    collected
  end
end
