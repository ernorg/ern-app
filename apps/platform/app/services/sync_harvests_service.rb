# frozen_string_literal: true

# Service object to calculate harvest details and create wallet snapshots
# Calculates balances from Deposit/Withdraw events instead of RPC calls
class SyncHarvestsService < ServiceBase
  # Matches Solidity's 1e18 precision for cumulativeRewardPerShare calculations
  PRECISION = 10**18

  def initialize(contract_event, underlying_yield, reward_bought, fee_taken, cumulative_reward_per_share)
    @contract_event = contract_event
    @underlying_yield = underlying_yield
    @reward_bought = reward_bought
    @fee_taken = fee_taken
    @cumulative_reward_per_share = cumulative_reward_per_share
  end

  def call
    harvest = create_harvest_record
    return failure(error: "Failed to create harvest record") unless harvest

    success(harvest:)
  rescue StandardError => e
    Rails.logger.error "[SyncHarvestsService] Failed to calculate harvest details: #{e.message}"
    Rails.logger.error e.backtrace.first(5).join("\n")
    failure(error: e.message)
  end

  private

  def create_harvest_record
    # Calculate balances from events (no RPC calls needed)
    wallet_balances = calculate_balances_from_events
    total_supply = wallet_balances.values.sum { |data| data[:balance].to_i }.to_s

    harvest = Harvest.find_or_initialize_by(transaction_hash: @contract_event.transaction_hash)
    harvest.update!(
      block_hash: @contract_event.block_hash,
      block_number: @contract_event.block_number,
      block_timestamp: @contract_event.block_timestamp,
      contract_address: @contract_event.contract_address,
      underlying_yield: @underlying_yield,
      reward_bought: @reward_bought,
      fee_taken: @fee_taken,
      cumulative_reward_per_share: @cumulative_reward_per_share,
      total_supply:,
      contract_event: @contract_event,
      harvest_fee_bps: calculate_harvest_fee_bps
    )

    # Create wallet snapshots
    create_wallet_snapshots(harvest, wallet_balances)

    Rails.logger.info "[SyncHarvestsService] Created/updated Harvest record for transaction #{@contract_event.transaction_hash}"
    harvest
  end

  def create_wallet_snapshots(harvest, wallet_balances)
    total_supply_int = harvest.total_supply_int
    underlying_yield_int = harvest.underlying_yield_int

    # Use the actual on-chain cumulativeRewardPerShare values to compute
    # the delta, rather than recomputing from userRewards/totalSupply.
    # This ensures we match the contract's exact integer arithmetic.
    current_crps = harvest.cumulative_reward_per_share_int
    previous_crps = previous_cumulative_reward_per_share(harvest)

    yield_delta_crps = total_supply_int > 0 ? (underlying_yield_int * PRECISION) / total_supply_int : 0

    wallet_balances.each do |address, data|
      balance_int = data[:balance].to_i

      user_yield = ((yield_delta_crps * balance_int) / PRECISION).to_s

      # Match Solidity's _claimableYield exactly — two separate integer divisions:
      #   accumulatedReward    = (cumulativeRewardPerShare * userShares) / 1e18
      #   userLastAccumulated  = (lastCumulativeRewardPerShare * userShares) / 1e18
      #   claimable            = accumulatedReward - userLastAccumulated
      accumulated_reward = (current_crps * balance_int) / PRECISION
      last_accumulated   = (previous_crps * balance_int) / PRECISION
      user_rewards = (accumulated_reward - last_accumulated).to_s

      snapshot = harvest.wallet_snapshots.find_or_initialize_by(wallet_address: address)
      snapshot.update!(
        balance: data[:balance],
        user_yield:,
        user_rewards:
      )
    end
  end

  def calculate_balances_from_events
    harvest_block = @contract_event.block_number.to_i

    # Get all deposits and withdrawals up to the harvest block
    deposits = events_up_to_block(ContractEvent::DEPOSIT, harvest_block)
    withdrawals = events_up_to_block(ContractEvent::WITHDRAW, harvest_block)

    # Aggregate deposits by user
    balances = Hash.new(0)
    deposits.each do |event|
      address = event.args["user"]&.downcase
      amount = event.args["amount"].to_i
      next unless address
      balances[address] ||= 0
      balances[address] += amount
    end

    # Subtract withdrawals
    # The Withdraw event emits (user, amountAfterFee, fee) but the contract
    # burns the FULL amount of shares: _burn(msg.sender, amount) where
    # amount = amountAfterFee + fee. We must subtract both to match totalSupply().
    withdrawals.each do |event|
      address = event.args["user"]&.downcase
      amount_after_fee = event.args["amount"].to_i
      fee = event.args["fee"].to_i
      shares_burned = amount_after_fee + fee
      next unless address
      balances[address] ||= 0
      balances[address] -= shares_burned
    end

    # Calculate total supply for percentage calculation
    total_supply = balances.values.sum

    # Build result hash with only non-zero balances
    result = {}
    balances.each do |address, balance|
      next unless balance > 0

      percentage = total_supply > 0 ? (balance.to_f / total_supply * 100) : 0.0

      result[address] = {
        balance: balance.to_s,
        percentage:
      }
    end

    result
  rescue StandardError => e
    Rails.logger.error "[SyncHarvestsService] Failed to calculate balances from events: #{e.message}"
    Rails.logger.error e.backtrace.first(5).join("\n")
    {}
  end

  # Fetch the cumulativeRewardPerShare from the harvest immediately before this one.
  # Returns 0 for the very first harvest (matching the contract's initial state).
  def previous_cumulative_reward_per_share(harvest)
    previous_harvest = Harvest
      .where(contract_address:)
      .where("block_number < ?", harvest.block_number)
      .order(block_number: :desc)
      .first

    previous_harvest&.cumulative_reward_per_share_int || 0
  end

  def events_up_to_block(event_name, block_number)
    ContractEvent
      .by_event(event_name)
      .where(contract_address:)
      .where("block_number <= ?", block_number)
  end

  # Look up the harvest fee BPS from the most recent FeeUpdated event
  # at or before the harvest block. Falls back to deriving from fee_taken/reward_bought.
  def calculate_harvest_fee_bps
    fee_event = events_up_to_block(ContractEvent::FEE_UPDATED, @contract_event.block_number.to_i)
                  .order(block_number: :desc, log_index: :desc)
                  .first

    return fee_event.args["newHarvestFee"].to_i if fee_event

    # Fallback: derive from on-chain amounts
    reward_bought = @reward_bought.to_i
    return 0 if reward_bought.zero?

    (@fee_taken.to_i * 10_000) / reward_bought
  end

  def contract_address
    @contract_address ||= @contract_event.contract_address
  end
end
