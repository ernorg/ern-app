# frozen_string_literal: true

class ContractEventPollerJob < ApplicationJob
  queue_as :default
  limits_concurrency to: 1, key: ->(contract) { "contract_event_poller:#{contract.id}" }, on_conflict: :discard

  def perform(contract)
    @contract = contract
    return unless @contract && rpc_client

    latest_block = rpc_client.call("eth_blockNumber")["result"].to_i(16)
    # Only process confirmed blocks to avoid reorgs
    confirmation_blocks = Config.get_int("confirmation_blocks", default: 1)
    current_block = latest_block - confirmation_blocks
    from_block = [ @contract.last_indexed_block + 1, @contract.start_block ].max

    # Don't process if we're already caught up, but still mark as polled
    if from_block > current_block
      @contract.update!(last_polled_at: Time.current)
      return
    end

    # Process in chunks to avoid RPC limits
    max_block_range = Config.get_int("max_eth_get_logs_blocks", default: 10)
    while from_block <= current_block
      to_block = [ from_block + max_block_range - 1, current_block ].min

      fetch_and_store_events(from_block, to_block)

      # Update checkpoint after each chunk
      update_last_indexed_block(to_block)
      from_block = to_block + 1

      # Throttle RPC calls between chunks
      sleep_seconds = Config.get_int("event_poller_sleep_seconds", default: 1)
      sleep(sleep_seconds) if from_block <= current_block
    end

    # Process any unprocessed events
    event_processor.process_pending_events
  rescue StandardError => e
    Rails.logger.error "[ContractEventPollerJob] Error: #{e.message}"
    Rails.logger.error e.backtrace.first(10).join("\n")
    raise e # Re-raise to trigger retry
  end

  private

  def fetch_and_store_events(from_block, to_block)
    Rails.logger.info "[ContractEventPollerJob] Fetching events from block #{from_block} to #{to_block} (confirmed) for #{@contract.name}"

    response = rpc_client.call("eth_getLogs", [ {
      address: @contract.address,
      fromBlock: "0x#{from_block.to_s(16)}",
      toBlock: "0x#{to_block.to_s(16)}"
    } ])

    logs = response["result"] || []

    Rails.logger.info "[ContractEventPollerJob] Found #{logs.size} events"

    event_processor.store_events(logs)
  end

  def update_last_indexed_block(block_number)
    @contract.update!(last_indexed_block: block_number, last_polled_at: Time.current)
  end

  def event_processor
    @event_processor ||= ContractEventProcessor.new
  end

  def rpc_client
    @rpc_client ||= begin
      url = Config.get("event_poller_rpc_url").presence || Config.get("eth_rpc_url")
      EthRpcClient.new(url)
    end
  end
end
