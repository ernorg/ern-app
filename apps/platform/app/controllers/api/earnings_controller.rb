# frozen_string_literal: true

class Api::EarningsController < Api::BaseController
  before_action :require_wallet

  PERIODS = {
    "7d" => 7.days,
    "30d" => 30.days,
    "3m" => 3.months
  }.freeze

  def show
    period = params[:period]
    period_start = PERIODS[period]&.ago
    contract_address = params[:contract_address]&.downcase

    v1_scope = HarvestWalletSnapshot
      .for_wallet(current_wallet.address)
      .joins(:harvest)
      .where(harvests: { contract_version: 1 })
    v1_scope = v1_scope.where(harvests: { block_timestamp: period_start.. }) if period_start
    v1_scope = v1_scope.where(harvests: { contract_address: }) if contract_address

    v1_wei = v1_scope.sum("COALESCE(harvest_wallet_snapshots.user_rewards::numeric, 0)")

    # V2 backend earnings are realized claims only.
    # Frontend adds current unclaimed rewards from on-chain reads.
    v2_scope = Claim.for_wallet(current_wallet.address)
    v2_scope = v2_scope.where(block_timestamp: period_start..) if period_start
    if contract_address
      contract = Contract.find_by_address(contract_address)
      v2_scope = contract ? v2_scope.where(contract:) : v2_scope.none
    end
    v2_wei = v2_scope.sum("CAST(amount AS numeric)")

    total_wbtc_earned = (v1_wei + v2_wei).to_f / 1e8

    wbtc_rate = exchange_rates&.dig("wBTC")
    usd_value = wbtc_rate ? total_wbtc_earned * wbtc_rate : 0

    render json: { total_wbtc_earned:, usd_value: }
  end
end
