# frozen_string_literal: true

module Maintenance
  # Runs the same work as WeeklyContractSnapshotCollectionJob (Monday cron).
  # Use to collect this week’s snapshots after deploy or to retry without waiting.
  class RunWeeklyContractSnapshotCollectionTask < MaintenanceTasks::Task
    no_collection

    def process
      WeeklyContractSnapshotCollectionJob.perform_now
    end
  end
end
