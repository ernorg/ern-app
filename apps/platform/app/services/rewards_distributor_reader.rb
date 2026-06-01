# frozen_string_literal: true

require "eth"

class RewardsDistributorReader < ServiceBase
  CLAIMED_EVENT_SIGNATURE = "Claimed(address,address,uint256)"

  def initialize(user_address:)
    @user_address = normalize_address(user_address)
  end

  def call
    return failure(error: "Missing user address") if @user_address.blank?
    return failure(error: "Missing rewards_distributor_address") if rewards_distributor_address.blank?
    return failure(error: "Missing reward_token_address") if reward_token_address.blank?

    claimable_wei = fetch_claimable
    claimed_events = fetch_claimed_events

    success(claimable_wei:, claimed_events:)
  rescue StandardError => e
    Rails.logger.error "[RewardsDistributorReader] Failed: #{e.message}"
    failure(error: e.message)
  end

  private

  def fetch_claimable
    data = claimable_selector + pad_address(reward_token_address) + pad_address(@user_address)
    response = rpc_client.call("eth_call", [ { to: rewards_distributor_address, data: }, "latest" ])
    result = response["result"]
    return 0 if result.blank? || result == "0x"

    result.to_i(16)
  end

  def fetch_claimed_events
    response = rpc_client.call("eth_getLogs", [ {
      address: rewards_distributor_address,
      topics: [ claimed_topic, topic_for_address(reward_token_address), topic_for_address(@user_address) ],
      fromBlock: from_block_hex,
      toBlock: "latest"
    } ])

    logs = response["result"] || []
    block_cache = {}

    logs.map do |log|
      block_number_hex = log["blockNumber"]
      block_timestamp = decode_block_timestamp(log["blockTimestamp"]) || fetch_block_timestamp(block_number_hex, block_cache)

      {
        transaction_hash: log["transactionHash"],
        block_number: block_number_hex&.to_i(16),
        log_index: log["logIndex"]&.to_i(16),
        amount: decode_uint256(log["data"]),
        block_timestamp:
      }
    end
  rescue StandardError => e
    Rails.logger.error "[RewardsDistributorReader] Failed to fetch Claimed events: #{e.message}"
    []
  end

  def fetch_block_timestamp(block_number_hex, block_cache)
    return nil if block_number_hex.blank?
    return block_cache[block_number_hex] if block_cache.key?(block_number_hex)

    response = rpc_client.call("eth_getBlockByNumber", [ block_number_hex, false ])
    timestamp_hex = response.dig("result", "timestamp")
    block_cache[block_number_hex] = decode_block_timestamp(timestamp_hex)
  rescue StandardError => e
    Rails.logger.error "[RewardsDistributorReader] Failed to fetch block timestamp: #{e.message}"
    block_cache[block_number_hex] = nil
  end

  def decode_block_timestamp(hex)
    return nil if hex.blank? || hex == "0x"

    Time.at(hex.to_i(16)).utc
  end

  def decode_uint256(hex)
    return 0 if hex.blank? || hex == "0x"

    hex.to_i(16)
  end

  def claimable_selector
    @claimable_selector ||= "0x" + keccak_hex("claimable(address,address)")[0, 8]
  end

  def claimed_topic
    @claimed_topic ||= "0x" + keccak_hex(CLAIMED_EVENT_SIGNATURE)
  end

  def keccak_hex(signature)
    Eth::Utils.keccak256(signature).delete_prefix("0x")
  end

  def topic_for_address(address)
    "0x" + pad_address(address)
  end

  def pad_address(address)
    address.delete_prefix("0x").downcase.rjust(64, "0")
  end

  def normalize_address(address)
    value = address.to_s.strip
    return "" if value.empty?

    value.start_with?("0x") ? value.downcase : "0x#{value.downcase}"
  end

  def from_block_hex
    start_block = Config.get_int("rewards_distributor_start_block", default: 0)
    "0x#{start_block.to_s(16)}"
  end

  def rewards_distributor_address
    @rewards_distributor_address ||= ENV.fetch("VITE_REWARDS_DISTRIBUTOR_ADDRESS")
  end

  def reward_token_address
    @reward_token_address ||= ENV["VITE_WBTC_ADDRESS"].presence
  end

  def rpc_client
    @rpc_client ||= EthRpcClient.new
  end
end
