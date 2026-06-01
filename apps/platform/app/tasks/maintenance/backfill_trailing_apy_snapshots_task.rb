# frozen_string_literal: true

module Maintenance
  # Seeds WeeklyContractSnapshot rows from external APIs for the full 10-year
  # history. Trailing APY is computed on-the-fly at query time.
  #
  # Run once after initial deployment (or whenever weekly data needs rebuilding).
  # Subsequent weeks are handled by WeeklyContractSnapshotCollectionJob.
  class BackfillTrailingApySnapshotsTask < MaintenanceTasks::Task
    no_collection

    MAX_LOOKBACK_YEARS = 10

    def process
      contracts = Contract.active
      errors = []

      Rails.logger.info("[BackfillTrailingApy] Starting backfill for #{contracts.count} active contracts")

      contracts.find_each.with_index(1) do |contract, idx|
        Rails.logger.info("[BackfillTrailingApy] [#{idx}] Processing #{contract.name} (#{contract.id})")
        Rails.logger.info("[BackfillTrailingApy] [#{idx}] Backfilling weekly snapshots for #{contract.name}...")
        backfill_weekly_snapshots(contract, errors)
        Rails.logger.info("[BackfillTrailingApy] [#{idx}] Finished #{contract.name}. Running error count: #{errors.size}")
      end

      if errors.any?
        Rails.logger.warn("[BackfillTrailingApy] Completed with #{errors.size} error(s)")
        errors.each { |e| Rails.logger.error("[BackfillTrailingApy] #{e}") }
      else
        Rails.logger.info("[BackfillTrailingApy] Completed successfully with 0 errors")
      end
    end

    private

    def backfill_weekly_snapshots(contract, errors)
      to_date = Date.current
      from_date = Date.new(to_date.year - MAX_LOOKBACK_YEARS, 1, 1)

      existing_weeks = contract.weekly_contract_snapshots
                               .where(week_start: from_date..to_date)
                               .pluck(:week_start)
                               .to_set

      weeks = weeks_between(from_date, to_date)
      missing_weeks = weeks.reject { |w| existing_weeks.include?(w) }

      Rails.logger.info(
        "[BackfillTrailingApy] #{contract.name}: #{weeks.size} total weeks " \
        "(#{from_date}..#{to_date}), #{existing_weeks.size} already exist, #{missing_weeks.size} to collect"
      )

      return if missing_weeks.empty?

      Rails.logger.info("[BackfillTrailingApy] #{contract.name}: fetching yield data for full range...")
      blend_result = TrailingApy::YieldBlender.call(
        contract:, asset: contract.underlying_asset, from_date:, to_date:
      )
      blend_by_week = blend_result.weeks.index_by { |w| w[:week_start] }

      Rails.logger.info("[BackfillTrailingApy] #{contract.name}: fetching price data for full range...")
      price_provider = resolve_price_provider(contract.counterparty_asset)
      price_data = price_provider.weekly_prices(from_date:, to_date:)
      price_by_week = price_data.index_by { |w| w[:week_start] }

      Rails.logger.info(
        "[BackfillTrailingApy] #{contract.name}: data fetched — " \
        "#{blend_by_week.size} yield weeks, #{price_by_week.size} price weeks. Building snapshots..."
      )

      collected = 0
      failed = 0

      missing_weeks.each_with_index do |week_start, i|
        week_entry = blend_by_week[week_start]
        price_entry = price_by_week[week_start]

        unless week_entry && price_entry
          failed += 1
          msg = "#{contract.name} week #{week_start}: missing #{'yield' unless week_entry} #{'price' unless price_entry} data"
          errors << msg
          Rails.logger.warn("[BackfillTrailingApy] #{msg}")
          next
        end

        snapshot = WeeklyContractSnapshot.find_or_initialize_by(contract:, week_start:)
        snapshot.assign_attributes(
          blended_apy: week_entry[:apy],
          counterparty_asset_price: price_entry[:price],
          provider_apys: week_entry[:provider_apys].map do |p|
            h = { "provider" => p[:provider], "apy" => p[:apy].to_f }
            h["provider_label"] = p[:provider_label] if p[:provider_label].present?
            h
          end,
          provider_allocations: week_entry[:allocations]
        )
        snapshot.save!
        collected += 1

        if ((i + 1) % 50).zero?
          Rails.logger.info("[BackfillTrailingApy] #{contract.name}: #{i + 1}/#{missing_weeks.size} weeks saved...")
        end
      rescue StandardError => e
        failed += 1
        msg = "#{contract.name} week #{week_start}: #{e.message}"
        errors << msg
        Rails.logger.warn("[BackfillTrailingApy] FAILED #{msg}")
      end

      Rails.logger.info(
        "[BackfillTrailingApy] #{contract.name}: weekly snapshots done — " \
        "collected #{collected}, failed #{failed}, skipped #{existing_weeks.size}"
      )
    end

    def resolve_price_provider(asset)
      klass = TrailingApy::CollectWeeklySnapshot::ASSET_PRICE_PROVIDERS[asset.upcase]
      raise ArgumentError, "No price provider for counterparty asset: #{asset}" unless klass

      klass.new
    end

    def weeks_between(from_date, to_date)
      weeks = []
      current = from_date.beginning_of_week(:monday)
      while current <= to_date
        weeks << current
        current += 1.week
      end
      weeks
    end
  end
end
