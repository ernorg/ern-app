# frozen_string_literal: true

module Maintenance
  # Retroactively creates HarvestWalletSnapshot rows for existing V2 harvests.
  # V2 harvests now generate snapshots going forward via SyncHarvestsV2Service,
  # but older V2 harvests need backfilling so the active-depositors timeline
  # covers V2 vaults from their inception.
  #
  # Safe to run multiple times — uses find_or_initialize_by for idempotency.
  class BackfillV2WalletSnapshotsTask < MaintenanceTasks::Task
    no_collection

    def process
      harvests = Harvest.where(contract_version: 2).order(:block_number)
      total = harvests.count
      Rails.logger.info("[BackfillV2WalletSnapshots] #{total} V2 harvests to process")

      harvests.find_each.with_index(1) do |harvest, idx|
        backfill_harvest(harvest)
        Rails.logger.info("[BackfillV2WalletSnapshots] [#{idx}/#{total}] Processed harvest #{harvest.id}") if (idx % 50).zero? || idx == total
      end

      Rails.logger.info("[BackfillV2WalletSnapshots] Done")
    end

    private

    def backfill_harvest(harvest)
      balances = wallet_balances_at_block(harvest.contract_address, harvest.block_number.to_i)

      balances.each do |address, balance|
        next unless balance.positive?

        snapshot = harvest.wallet_snapshots.find_or_initialize_by(wallet_address: address)
        snapshot.update!(balance: balance.to_s)
      rescue StandardError => e
        Rails.logger.warn("[BackfillV2WalletSnapshots] Failed snapshot for harvest #{harvest.id}, address #{address}: #{e.message}")
      end
    end

    def wallet_balances_at_block(contract_address, block_number)
      deposits = ContractEvent
        .by_event(ContractEvent::V2_DEPOSIT)
        .where(contract_address:)
        .where("block_number <= ?", block_number)
        .order(:block_number, :log_index)

      withdrawals = ContractEvent
        .by_event(ContractEvent::V2_WITHDRAW)
        .where(contract_address:)
        .where("block_number <= ?", block_number)
        .order(:block_number, :log_index)

      balances = Hash.new(0)

      deposits.find_each do |event|
        address = event.args["owner"]&.downcase
        next unless address

        balances[address] += event.args["shares"].to_i
      end

      withdrawals.find_each do |event|
        address = event.args["owner"]&.downcase
        next unless address

        balances[address] -= event.args["shares"].to_i
      end

      balances
    end
  end
end
