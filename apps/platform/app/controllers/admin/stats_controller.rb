# frozen_string_literal: true

class Admin::StatsController < Admin::BaseController
  def index
    contracts = Contract.active.order(:underlying_asset)

    # Aggregate total assets across all contracts
    total_assets = contracts.sum { |c| c.total_assets.to_i }
    last_harvest_at = contracts.map(&:last_harvest_at).compact.max

    aggregation = params[:aggregation].presence || "day"

    render inertia: "admin/stats", props: {
      total_assets: total_assets.to_s,
      contracts: contracts.as_json(
        only: [ :id, :name, :underlying_asset, :total_assets, :last_harvest_at ],
        methods: [ :address ]
      ),
      last_harvest_at:,
      stats: {
        total_wallets: Wallet.count,
        wallets_with_deposits: ContractEvent.deposits.where.not(owner_address: nil).distinct.count("lower(owner_address)"),
        total_referrals: Referral.count,
        locked_referrals: Wallet.where.not(locked_to_referral_id: nil).distinct.count(:locked_to_referral_id),
        total_events: ContractEvent.count,
        processed_events: ContractEvent.processed.count,
        unprocessed_events: ContractEvent.unprocessed.count
      },
      aggregation:,
      first_connected_wallets_timeline: first_connected_wallets_timeline(aggregation),
      deposit_withdrawal_volume: deposit_withdrawal_volume_timeline(aggregation),
      contract_names: contracts.pluck(:name),
      wbtc_rewards_timeline: wbtc_rewards_timeline(aggregation),
      active_depositors_timeline: active_depositors_timeline(aggregation),
      harvest_fees_timeline: harvest_fees_timeline(aggregation)
    }
  end

  private

  def deposit_withdrawal_volume_timeline(aggregation)
    Rails.cache.fetch("admin/stats/deposit_withdrawal_volume_timeline/#{aggregation}", expires_in: 1.hour) do
      events = ContractEvent
        .where(event_name: ContractEvent::DEPOSIT_WITHDRAW_EVENTS)
        .where.not(block_timestamp: nil)

      date_expr = aggregation == "month" ? "DATE_TRUNC('month', block_timestamp)" : "block_timestamp::date"
      amount_expr = <<~SQL.squish
        SUM(
          CASE
            WHEN event_name IN ('#{ContractEvent::V2_DEPOSIT}', '#{ContractEvent::V2_WITHDRAW}')
              THEN COALESCE((args->>'assets')::numeric, 0)
            ELSE COALESCE((args->>'amount')::numeric, 0)
          END
        )
      SQL

      # Group by date, contract_address, and event_name for per-contract breakdowns
      volumes_data = events
        .group(Arel.sql(date_expr), :contract_address, :event_name)
        .pluck(Arel.sql(date_expr), :contract_address, :event_name, Arel.sql(amount_expr))

      # Build contract name lookup
      contract_names = Contract.active.each_with_object({}) do |contract, memo|
        address = contract.address
        memo[address] = contract.name if address.present?
      end

      # Build a hash keyed by date with overall and per-contract deposit/withdrawal totals
      by_date = Hash.new do |h, k|
        h[k] = { deposits: 0, withdrawals: 0, contracts: Hash.new { |ch, ck| ch[ck] = { deposits: 0, withdrawals: 0 } } }
      end

      volumes_data.each do |date_key, contract_address, event_name, total_amount|
        date = date_key.to_date
        amount = total_amount.to_i
        if ContractEvent.deposit_event_name?(event_name)
          by_date[date][:deposits] += amount
          by_date[date][:contracts][contract_address][:deposits] += amount
        else
          by_date[date][:withdrawals] += amount
          by_date[date][:contracts][contract_address][:withdrawals] += amount
        end
      end

      date_format = aggregation == "month" ? "%Y-%m" : "%Y-%m-%d"
      label_format = aggregation == "month" ? "%b %Y" : "%b %d, %Y"

      by_date.sort_by { |date, _| date }.map do |date, volumes|
        point = {
          date: date.strftime(date_format),
          label: date.strftime(label_format),
          deposits: volumes[:deposits].to_s,
          withdrawals: volumes[:withdrawals].to_s
        }

        # Add per-contract net deposits keyed by contract name
        volumes[:contracts].each do |address, contract_volumes|
          name = contract_names[address] || address
          point[name] = (contract_volumes[:deposits] - contract_volumes[:withdrawals]).to_s
        end

        point
      end
    end
  end

  def wbtc_rewards_timeline(aggregation)
    Rails.cache.fetch("admin/stats/wbtc_rewards_timeline/#{aggregation}", expires_in: 1.hour) do
      date_expr = aggregation == "month" ? "DATE_TRUNC('month', block_timestamp)" : "block_timestamp::date"
      date_format = aggregation == "month" ? "%Y-%m" : "%Y-%m-%d"
      label_format = aggregation == "month" ? "%b %Y" : "%b %d, %Y"

      rewards = Harvest
        .where.not(block_timestamp: nil)
        .group(Arel.sql(date_expr))
        .order(Arel.sql(date_expr))
        .pluck(Arel.sql(date_expr), Arel.sql("SUM(reward_bought::numeric)"))

      cumulative = 0
      rewards.map do |date_key, total_reward|
        date = date_key.to_date
        cumulative += total_reward.to_i
        {
          date: date.strftime(date_format),
          label: date.strftime(label_format),
          daily: total_reward.to_i.to_s,
          cumulative: cumulative.to_s
        }
      end
    end
  end

  def first_connected_wallets_timeline(aggregation)
    Rails.cache.fetch("admin/stats/first_connected_wallets_timeline/#{aggregation}", expires_in: 1.hour) do
      base_scope = Wallet.where.not(first_connected_at: nil)

      date_expr = aggregation == "month" ? "DATE_TRUNC('month', first_connected_at)" : "first_connected_at::date"
      date_format = aggregation == "month" ? "%Y-%m" : "%Y-%m-%d"
      label_format = aggregation == "month" ? "%b %Y" : "%b %d, %Y"

      base_scope
        .group(Arel.sql(date_expr))
        .order(Arel.sql(date_expr))
        .count
        .map do |date_key, count|
          date = date_key.to_date
          { date: date.strftime(date_format), label: date.strftime(label_format), count: }
        end
    end
  end

  def harvest_fees_timeline(aggregation)
    Rails.cache.fetch("admin/stats/harvest_fees_timeline/#{aggregation}", expires_in: 1.hour) do
      date_expr = aggregation == "month" ? "DATE_TRUNC('month', block_timestamp)" : "block_timestamp::date"
      date_format = aggregation == "month" ? "%Y-%m" : "%Y-%m-%d"
      label_format = aggregation == "month" ? "%b %Y" : "%b %d, %Y"

      fees = Harvest
        .where.not(block_timestamp: nil)
        .group(Arel.sql(date_expr))
        .order(Arel.sql(date_expr))
        .pluck(Arel.sql(date_expr), Arel.sql("SUM(fee_taken::numeric)"))

      cumulative = 0
      fees.map do |date_key, total_fee|
        date = date_key.to_date
        cumulative += total_fee.to_i
        {
          date: date.strftime(date_format),
          label: date.strftime(label_format),
          daily: total_fee.to_i.to_s,
          cumulative: cumulative.to_s
        }
      end
    end
  end

  def active_depositors_timeline(aggregation)
    Rails.cache.fetch("admin/stats/active_depositors_timeline/#{aggregation}", expires_in: 1.hour) do
      date_expr = aggregation == "month" ? "DATE_TRUNC('month', harvests.block_timestamp)" : "harvests.block_timestamp::date"
      date_format = aggregation == "month" ? "%Y-%m" : "%Y-%m-%d"
      label_format = aggregation == "month" ? "%b %Y" : "%b %d, %Y"

      HarvestWalletSnapshot
        .joins(:harvest)
        .where.not(harvest_wallet_snapshots: { balance: "0" })
        .where.not(harvests: { block_timestamp: nil })
        .group(Arel.sql(date_expr))
        .order(Arel.sql(date_expr))
        .distinct
        .count(:wallet_address)
        .map do |date_key, count|
          date = date_key.to_date
          { date: date.strftime(date_format), label: date.strftime(label_format), count: }
        end
    end
  end
end
