# frozen_string_literal: true

# Service to sync reward allocations from the blockchain.
# Fetches AllocationAdded events from the RewardsDistributor contract
# and creates/updates RewardAllocation records.
#
# This service:
# - Fetches all AllocationAdded events from the chain
# - Groups events by transaction hash (each tx = one allocation batch)
# - Creates or updates RewardAllocation records with on-chain data
# - Updates status based on transaction receipt
#
# Usage:
#   result = SyncRewardAllocationsService.call
#
class SyncRewardAllocationsService < ServiceBase
  # Event signature: AllocationAdded(address indexed token, address indexed user, uint256 amount)
  # keccak256("AllocationAdded(address,address,uint256)")
  ALLOCATION_ADDED_TOPIC = "0x495ecbb07ba386fbad6e043b2ff2aeebe21285aff9502a280f8d5e1005794235"

  def call
    Rails.logger.info "[SyncRewardAllocationsService] Starting sync from blockchain"

    unless rewards_distributor_address.present? && reward_token_address.present?
      return failure(error: I18n.t("services.sync_reward_allocations.missing_env"))
    end

    # Fetch all AllocationAdded events
    events = fetch_allocation_events
    Rails.logger.info "[SyncRewardAllocationsService] Found #{events.size} AllocationAdded events"

    return success(message: "No events found", created: 0, updated: 0) if events.empty?

    # Group events by transaction hash
    events_by_tx = events.group_by { |e| e["transactionHash"] }
    Rails.logger.info "[SyncRewardAllocationsService] Found #{events_by_tx.size} unique transactions"

    created = 0
    updated = 0

    # Process each transaction
    events_by_tx.each do |tx_hash, tx_events|
      result = process_transaction(tx_hash, tx_events)
      created += 1 if result == :created
      updated += 1 if result == :updated
    end

    Rails.logger.info "[SyncRewardAllocationsService] Sync completed: #{created} created, #{updated} updated"
    success(created:, updated:)
  end

  private

  def process_transaction(tx_hash, events)
    # Check if we already have this allocation
    existing = RewardAllocation.find_by(transaction_hash: tx_hash)

    # Parse allocation data from events
    allocations_data = {}
    total_amount = 0
    block_number = nil

    events.each do |event|
      user_address = decode_address(event["topics"][2])
      amount = decode_uint256(event["data"])
      block_number ||= event["blockNumber"]&.to_i(16)

      # Accumulate amounts per user (in case same user appears multiple times)
      allocations_data[user_address] ||= 0
      allocations_data[user_address] += amount
      total_amount += amount
    end

    # Convert amounts to strings
    allocations_data = allocations_data.transform_values(&:to_s)

    # Fetch transaction receipt for status
    receipt = fetch_transaction_receipt(tx_hash)
    status = determine_status(receipt)
    confirmed_at = status == "confirmed" ? Time.current : nil

    if existing
      # Update existing record
      existing.update!(
        status:,
        total_amount: total_amount.to_s,
        allocations_count: allocations_data.size,
        allocations_data:,
        block_number: block_number || existing.block_number,
        confirmed_at: confirmed_at || existing.confirmed_at
      )
      Rails.logger.info "[SyncRewardAllocationsService] Updated allocation #{existing.id} (tx: #{tx_hash[0..10]}...)"
      :updated
    else
      # Create new record
      allocation = RewardAllocation.create!(
        transaction_hash: tx_hash,
        status:,
        total_amount: total_amount.to_s,
        allocations_count: allocations_data.size,
        allocations_data:,
        block_number:,
        submitted_at: Time.current,
        confirmed_at:
      )
      Rails.logger.info "[SyncRewardAllocationsService] Created allocation #{allocation.id} (tx: #{tx_hash[0..10]}...)"
      :created
    end
  rescue StandardError => e
    Rails.logger.error "[SyncRewardAllocationsService] Error processing tx #{tx_hash}: #{e.message}"
    nil
  end

  def fetch_allocation_events
    # Fetch logs for AllocationAdded events
    # Filter by token address (topic1) to only get events for our reward token
    token_topic = "0x" + reward_token_address.delete_prefix("0x").downcase.rjust(64, "0")

    response = rpc_client.call("eth_getLogs", [ {
      address: rewards_distributor_address,
      topics: [ ALLOCATION_ADDED_TOPIC, token_topic ],
      fromBlock: from_block_hex,
      toBlock: "latest"
    } ])

    response["result"] || []
  rescue StandardError => e
    Rails.logger.error "[SyncRewardAllocationsService] Failed to fetch events: #{e.message}"
    []
  end

  def fetch_transaction_receipt(tx_hash)
    response = rpc_client.call("eth_getTransactionReceipt", [ tx_hash ])
    response["result"]
  rescue StandardError => e
    Rails.logger.error "[SyncRewardAllocationsService] Failed to fetch receipt for #{tx_hash}: #{e.message}"
    nil
  end

  def determine_status(receipt)
    return "submitted" unless receipt

    status_code = receipt["status"]&.to_i(16)
    status_code == 1 ? "confirmed" : "failed"
  end

  def decode_address(hex)
    return nil unless hex

    # Address is in the last 40 characters of the 64-char padded value
    "0x" + hex[-40..]
  end

  def decode_uint256(hex)
    return 0 unless hex && hex != "0x"

    hex.to_i(16)
  end

  def from_block_hex
    # Start from a reasonable block or use config
    # Default to 0 to get all events, but in production you'd want to set a start block
    start_block = Config.get_int("rewards_distributor_start_block", default: 0)
    "0x#{start_block.to_s(16)}"
  end

  def rewards_distributor_address
    @rewards_distributor_address ||= ENV["VITE_REWARDS_DISTRIBUTOR_ADDRESS"].presence
  end

  def reward_token_address
    @reward_token_address ||= ENV["VITE_WBTC_ADDRESS"].presence
  end

  def rpc_client
    @rpc_client ||= EthRpcClient.new
  end
end
