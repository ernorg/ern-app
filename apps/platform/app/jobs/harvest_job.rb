# frozen_string_literal: true

# Job that performs harvest on a single yield contract.
# 1. Checks if harvest is possible via canHarvest()
# 2. Submits the harvest transaction
# 3. Waits for confirmation
#
# The Harvest event is picked up by ContractEventPollerJob, which triggers
# SyncHarvestsService and CalculateReferralRewardsService via the event system.
class HarvestJob < ApplicationJob
  queue_as :default
  limits_concurrency to: 1, key: ->(contract) { "harvest:#{contract.id}" }, on_conflict: :discard

  # Retry with exponential backoff for transient failures
  retry_on EthTransactionClient::TransactionError, wait: :polynomially_longer, attempts: 1
  retry_on EthTransactionClient::ConfirmationTimeoutError, wait: 3.minutes, attempts: 1
  retry_on StandardError, wait: 5.minutes, attempts: 3

  # Don't retry if harvester is not configured
  discard_on ArgumentError

  WBTC_DECIMALS = 8
  SLIPPAGE_BPS = 500 # 5%
  PRICE_STALENESS_THRESHOLD = 2.minutes

  def perform(contract)
    @contract = contract

    logger.info "[HarvestJob] Starting harvest for contract: #{@contract.name} (#{@contract.address})"

    # Check if harvester private key is configured
    unless tx_client.address
      logger.warn "[HarvestJob] Harvester private key not configured, skipping"
      raise ArgumentError, "Harvester private key not configured"
    end

    # Step 1: Check if we can harvest
    can_harvest, yield_amount = tx_client.can_harvest?(@contract.address)

    unless can_harvest
      logger.info "[HarvestJob] Cannot harvest yet for #{@contract.name}. Yield amount: #{yield_amount}"
      return
    end

    # Skip if there's no actual yield (canHarvest may return true due to time passing)
    if yield_amount.zero?
      logger.info "[HarvestJob] No yield available for #{@contract.name}, skipping harvest"
      return
    end

    logger.info "[HarvestJob] Can harvest #{@contract.name}. Yield amount: #{yield_amount}"

    # Step 2: Calculate slippage-protected minOut from oracle prices
    min_out = Rails.env.development? ? 0 : calculate_min_out(yield_amount)
    logger.info "[HarvestJob] Calculated min_out: #{min_out} (yield: #{yield_amount})"

    # Step 3: Submit harvest transaction
    tx_hash = tx_client.harvest(@contract.address, min_out:)

    logger.info "[HarvestJob] Harvest transaction submitted: #{tx_hash}"

    # Step 4: Wait for confirmation
    receipt = tx_client.wait_for_confirmation(tx_hash)

    logger.info "[HarvestJob] Harvest transaction confirmed in block #{receipt['blockNumber'].to_i(16)}"

    # Update last_harvest_at on the contract
    @contract.update!(last_harvest_at: Time.current)

    logger.info "[HarvestJob] Harvest completed successfully for #{@contract.name}"
  rescue EthTransactionClient::TransactionError => e
    logger.error "[HarvestJob] Transaction failed for #{@contract.name}: #{e.message}"
    raise
  rescue StandardError => e
    logger.error "[HarvestJob] Error harvesting #{@contract.name}: #{e.message}"
    logger.error e.backtrace.first(5).join("\n")
    raise
  end

  private

  # Calculate minimum acceptable wBTC output for a given yield amount.
  # Uses Alchemy oracle prices with a slippage tolerance and freshness check.
  def calculate_min_out(yield_amount_raw)
    asset = @contract.underlying_asset
    rates = prices_client.exchange_rates_with_timestamps(["WBTC", asset])
    validate_price_freshness!(rates)

    wbtc_price = rates["WBTC"][:price]
    asset_price = rates[asset][:price]

    # Convert yield from smallest units to USD value, then to wBTC units (8 decimals)
    usd_value = yield_amount_raw.to_f * asset_price / (10**@contract.decimals)
    wbtc_units = (usd_value / wbtc_price) * (10**WBTC_DECIMALS)

    # Apply slippage tolerance
    min_out = (wbtc_units * (10_000 - SLIPPAGE_BPS) / 10_000).floor

    raise StandardError, "Calculated min_out is zero — yield too small or price data stale" if min_out <= 0

    min_out
  end

  def validate_price_freshness!(rates)
    now = Time.current
    rates.each_key do |symbol|
      entry = rates[symbol]
      price = entry&.dig(:price)
      updated_at = entry&.dig(:last_updated_at)

      unless price&.positive?
        raise StandardError, "Missing or non-positive price for #{symbol} (price=#{price})"
      end

      unless updated_at
        raise StandardError, "Missing timestamp for #{symbol} price"
      end

      if updated_at > now
        raise StandardError,
          "Future-dated price for #{symbol}: updated_at=#{updated_at.iso8601} (now=#{now.iso8601})"
      end

      age = now - updated_at
      if age > PRICE_STALENESS_THRESHOLD
        raise StandardError,
          "Stale price for #{symbol}: #{age.round}s old (threshold=#{PRICE_STALENESS_THRESHOLD.to_i}s, updated_at=#{updated_at.iso8601})"
      end
    end
  end

  def prices_client
    @prices_client ||= AlchemyPricesClient.new
  end

  def tx_client
    @tx_client ||= EthTransactionClient.new(
      private_key: ENV.fetch("HARVESTER_PRIVATE_KEY"),
      rpc_url: Config.get("eth_rpc_url")
    )
  end
end
