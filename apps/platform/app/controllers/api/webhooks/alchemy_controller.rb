# frozen_string_literal: true

class Api::Webhooks::AlchemyController < Api::BaseController
  # Webhooks are sent by Alchemy, not our frontend — skip CSRF and wallet auth
  skip_before_action :verify_authenticity_token
  before_action :verify_signature

  def create
    payload = JSON.parse(request.body.read)
    logs = extract_logs(payload)

    if logs.empty?
      Rails.logger.info "[AlchemyWebhook] Received webhook with no relevant logs"
      head :ok
      return
    end

    processor = ContractEventProcessor.new
    stored = processor.store_events(logs)

    Rails.logger.info "[AlchemyWebhook] Stored #{stored.size} events from #{logs.size} logs"

    processor.process_pending_events

    head :ok
  rescue JSON::ParserError => e
    Rails.logger.error "[AlchemyWebhook] Invalid JSON: #{e.message}"
    head :bad_request
  end

  private

  # Verify the x-alchemy-signature header using HMAC SHA-256
  def verify_signature
    signing_key = ENV["ALCHEMY_WEBHOOK_SIGNING_KEY"]

    unless signing_key.present?
      Rails.logger.error "[AlchemyWebhook] ALCHEMY_WEBHOOK_SIGNING_KEY is not configured"
      head :internal_server_error
      return
    end

    signature = request.headers["x-alchemy-signature"]

    unless signature.present?
      Rails.logger.warn "[AlchemyWebhook] Missing x-alchemy-signature header"
      head :unauthorized
      return
    end

    body = request.body.read
    request.body.rewind

    expected = OpenSSL::HMAC.hexdigest("SHA256", signing_key, body)

    unless ActiveSupport::SecurityUtils.secure_compare(expected, signature)
      Rails.logger.warn "[AlchemyWebhook] Invalid signature"
      head :unauthorized
    end
  end

  # Extract log entries from Alchemy webhook payload and normalize them
  # into eth_getLogs-compatible format for ContractEventProcessor.
  def extract_logs(payload)
    block = payload.dig("event", "data", "block")
    return [] unless block

    block_hash = block["hash"]
    block_number = block["number"]
    block_timestamp = block["timestamp"]
    raw_logs = block["logs"] || []

    # Only process logs for contracts we track
    tracked_addresses = Contract.addresses.to_set

    raw_logs.filter_map do |log|
      address = log.dig("account", "address")&.downcase
      next unless tracked_addresses.include?(address)

      normalize_log(log, block_hash:, block_number:, block_timestamp:)
    end
  end

  # Transform an Alchemy GraphQL webhook log into eth_getLogs format
  # so ContractEventProcessor can handle it uniformly.
  def normalize_log(log, block_hash:, block_number:, block_timestamp:)
    tx = log["transaction"] || {}

    {
      "transactionHash" => tx["hash"],
      "logIndex" => log["index"],
      "topics" => log["topics"],
      "data" => log["data"],
      "blockHash" => block_hash,
      "blockNumber" => block_number,
      "blockTimestamp" => block_timestamp,
      "address" => log.dig("account", "address")&.downcase
    }
  end
end
