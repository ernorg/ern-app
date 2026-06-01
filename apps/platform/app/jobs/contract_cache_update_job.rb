# frozen_string_literal: true

class ContractCacheUpdateJob < ApplicationJob
  queue_as :default
  limits_concurrency to: 1, key: ->(contract) { "contract_cache_update:#{contract.id}" }, on_conflict: :discard

  # totalAssets() function selector: keccak256("totalAssets()")[:4]
  TOTAL_ASSETS_SELECTOR = "0x01e1d114"

  def perform(contract)
    @contract = contract
    return unless @contract

    update_total_assets
  end

  private

  def update_total_assets
    total_assets = fetch_total_assets
    return unless total_assets

    @contract.update!(total_assets:)
    Rails.logger.info "[ContractCacheUpdateJob] Updated total_assets for #{@contract.name}: #{total_assets}"
  end

  def fetch_total_assets
    response = rpc_client.call("eth_call", [
      { to: @contract.address, data: TOTAL_ASSETS_SELECTOR },
      "latest"
    ])

    result = response["result"]
    return nil unless result && result != "0x"

    result.to_i(16).to_s
  rescue StandardError => e
    Rails.logger.error "[ContractCacheUpdateJob] Failed to fetch totalAssets: #{e.message}"
    nil
  end

  def rpc_client
    @rpc_client ||= EthRpcClient.new
  end
end
