# frozen_string_literal: true

# Persists V2 vault Harvest rows from on-chain Harvest logs. Total supply is derived
# from ERC4626 share events (V2Deposit / V2Withdraw). Wallet-level earnings and
# referral rewards for V2 use Claim records + CalculateV2ReferralRewardsService.
class SyncHarvestsV2Service < ServiceBase
  def initialize(contract_event, underlying_yield, reward_bought, fee_taken, stream_duration)
    @contract_event = contract_event
    @underlying_yield = underlying_yield
    @reward_bought = reward_bought
    @fee_taken = fee_taken
    @stream_duration = stream_duration
  end

  def call
    harvest = create_harvest_record
    return failure(error: "Failed to create harvest record") unless harvest

    success(harvest:)
  rescue StandardError => e
    Rails.logger.error "[SyncHarvestsV2Service] Failed: #{e.message}"
    Rails.logger.error e.backtrace.first(5).join("\n")
    failure(error: e.message)
  end

  private

  def create_harvest_record
    wallet_balances = calculate_wallet_balances
    total_supply = wallet_balances.values.select(&:positive?).sum.to_s

    harvest = Harvest.find_or_initialize_by(transaction_hash: @contract_event.transaction_hash)
    harvest.update!(
      block_hash: @contract_event.block_hash,
      block_number: @contract_event.block_number,
      block_timestamp: @contract_event.block_timestamp,
      contract_address: @contract_event.contract_address,
      contract_version: 2,
      underlying_yield: @underlying_yield,
      reward_bought: @reward_bought,
      fee_taken: @fee_taken,
      cumulative_reward_per_share: nil,
      stream_duration: @stream_duration.to_i,
      total_supply:,
      contract_event: @contract_event,
      harvest_fee_bps: calculate_protocol_fee_bps
    )

    create_wallet_snapshots(harvest, wallet_balances)

    Rails.logger.info "[SyncHarvestsV2Service] Harvest #{@contract_event.transaction_hash}"
    harvest
  end

  def calculate_wallet_balances
    harvest_block = @contract_event.block_number.to_i

    deposits = events_up_to_block(ContractEvent::V2_DEPOSIT, harvest_block)
    withdrawals = events_up_to_block(ContractEvent::V2_WITHDRAW, harvest_block)

    balances = Hash.new(0)
    deposits.each do |event|
      address = event.args["owner"]&.downcase
      shares = event.args["shares"].to_i
      next unless address

      balances[address] += shares
    end

    withdrawals.each do |event|
      address = event.args["owner"]&.downcase
      shares = event.args["shares"].to_i
      next unless address

      balances[address] -= shares
    end

    balances
  rescue StandardError => e
    Rails.logger.error "[SyncHarvestsV2Service] Wallet balance calc failed: #{e.message}"
    Rails.logger.error e.backtrace.first(5).join("\n")
    raise
  end

  def create_wallet_snapshots(harvest, wallet_balances)
    harvest.wallet_snapshots.each do |snapshot|
      balance = wallet_balances[snapshot.wallet_address].to_i
      if balance.positive?
        snapshot.update!(balance: balance.to_s)
      else
        snapshot.update!(balance: "0")
      end
    end

    wallet_balances.each do |address, balance|
      next unless balance.positive?

      snapshot = harvest.wallet_snapshots.find_or_initialize_by(wallet_address: address)
      snapshot.update!(balance: balance.to_s) if snapshot.new_record? || snapshot.balance != balance.to_s
    end
  end

  def events_up_to_block(event_name, block_number)
    ContractEvent
      .by_event(event_name)
      .where(contract_address:)
      .where("block_number <= ?", block_number)
      .order(:block_number, :log_index)
  end

  def calculate_protocol_fee_bps
    fee_event = events_up_to_block(ContractEvent::PROTOCOL_FEE_UPDATED, @contract_event.block_number.to_i)
                  .order(block_number: :desc, log_index: :desc)
                  .first

    return fee_event.args["newFeeBps"].to_i if fee_event

    reward_bought = @reward_bought.to_i
    return 0 if reward_bought.zero?

    (@fee_taken.to_i * 10_000) / reward_bought
  end

  def contract_address
    @contract_address ||= @contract_event.contract_address
  end
end
