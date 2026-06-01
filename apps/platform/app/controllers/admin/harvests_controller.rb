# frozen_string_literal: true

class Admin::HarvestsController < Admin::BaseController
  def index
    harvests = Harvest.recent.includes(:wallet_snapshots)

    # Apply contract address filter
    if params[:contract_address].present?
      harvests = harvests.for_contract(params[:contract_address])
    end

    # Apply search filter (transaction hash)
    if params[:search].present?
      search_term = ActiveRecord::Base.sanitize_sql_like(params[:search].strip.downcase)
      harvests = harvests.where("LOWER(transaction_hash) LIKE ?", "%#{search_term}%")
    end

    harvests = harvests.paginate(page: params[:page], per_page: PER_PAGE)

    render inertia: "admin/contract/harvests", props: {
      harvests: harvests.map { |h| harvest_json(h) },
      pagination: pagination_props(harvests),
      search: params[:search] || "",
      contract_address: params[:contract_address] || "",
      contracts: Contract.active.as_json(only: [ :id, :name ], methods: [ :address ]),
      stats: harvest_stats
    }
  end

  def trigger
    HarvestDispatcherJob.perform_later(force: true)
    message = "Harvest job force-triggered for all contracts"
    respond_to do |format|
      format.html { redirect_to admin_harvests_path, notice: message }
      format.json { render json: { message: } }
    end
  end

  def sync
    Contract.active.find_each do |contract|
      ContractEventPollerJob.perform_later(contract)
    end
    message = "Sync started for all active contracts"
    respond_to do |format|
      format.html { redirect_to admin_harvests_path, notice: message }
      format.json { render json: { message: } }
    end
  end

  def recalculate_referral_rewards
    harvest = Harvest.find(params[:id])
    result = CalculateReferralRewardsService.call(harvest)

    if result.success?
      redirect_to admin_harvest_path(harvest), notice: "Referral rewards recalculated"
    else
      redirect_to admin_harvest_path(harvest), alert: result.error
    end
  end

  def show
    harvest = Harvest.find(params[:id])
    # Order by percentage calculated in SQL (balance / total_supply * 100)
    total_supply_value = harvest.total_supply_int
    if total_supply_value.zero?
      wallet_snapshots = harvest.wallet_snapshots.order(balance: :desc)
    else
      # Use sanitize_sql_array to safely interpolate the total_supply value
      wallet_snapshots = harvest.wallet_snapshots.order(
        Arel.sql(
          ActiveRecord::Base.sanitize_sql_array(
            [ "CAST(balance AS NUMERIC) / ? * 100 DESC", total_supply_value ]
          )
        )
      )
    end

    # Apply search filter if provided
    if params[:search].present?
      search_term = ActiveRecord::Base.sanitize_sql_like(params[:search].strip.downcase)
      wallet_snapshots = wallet_snapshots.where("LOWER(wallet_address) LIKE ?", "%#{search_term}%")
    end

    wallet_snapshots = wallet_snapshots.paginate(page: params[:page], per_page: PER_PAGE)

    render inertia: "admin/contract/harvest", props: {
      harvest: harvest_json(harvest),
      wallet_snapshots: wallet_snapshots.map { |snapshot| wallet_snapshot_json(snapshot) },
      pagination: pagination_props(wallet_snapshots),
      search: params[:search] || ""
    }
  end

  private

  def harvest_stats
    last_harvest = Harvest.recent.first
    interval_hours = Config.get("harvest_interval_hours")&.to_i || 6

    # Find the most recent harvest time across all contracts
    last_harvest_at = Contract.active.maximum(:last_harvest_at)

    # Calculate next harvest time
    next_harvest_at = if last_harvest_at
      last_harvest_at + interval_hours.hours
    else
      Time.current
    end

    {
      last_harvest: last_harvest ? {
        id: last_harvest.id,
        transaction_hash: last_harvest.transaction_hash,
        created_at: last_harvest.created_at,
        underlying_yield: last_harvest.underlying_yield,
        reward_bought: last_harvest.reward_bought
      } : nil,
      last_harvest_at: last_harvest_at&.iso8601,
      next_harvest_at: next_harvest_at.iso8601,
      interval_hours:
    }
  end

  def harvest_json(harvest)
    result = {
      id: harvest.id,
      transaction_hash: harvest.transaction_hash,
      block_hash: harvest.block_hash,
      block_number: harvest.block_number,
      block_timestamp: harvest.block_timestamp,
      contract_address: harvest.contract_address,
      underlying_yield: harvest.underlying_yield,
      reward_bought: harvest.reward_bought,
      fee_taken: harvest.fee_taken,
      cumulative_reward_per_share: harvest.cumulative_reward_per_share,
      total_supply: harvest.total_supply,
      created_at: harvest.created_at
    }

    # Include wallet_snapshots if they're loaded (for index page preview)
    if harvest.association(:wallet_snapshots).loaded?
      result[:wallet_snapshots] = harvest.wallet_snapshots.map do |snapshot|
        {
          wallet_address: snapshot.wallet_address,
          balance: snapshot.balance,
          percentage: snapshot.percentage,
          user_yield: snapshot.user_yield,
          user_rewards: snapshot.user_rewards
        }
      end
    end

    result
  end

  def wallet_snapshot_json(snapshot)
    wallet = Wallet.find_by_address(snapshot.wallet_address)
    {
      id: snapshot.id,
      wallet_address: snapshot.wallet_address,
      wallet_id: wallet&.id,
      balance: snapshot.balance,
      percentage: snapshot.percentage,
      user_yield: snapshot.user_yield,
      user_rewards: snapshot.user_rewards
    }
  end
end
