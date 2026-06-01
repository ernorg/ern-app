# frozen_string_literal: true

# Job that performs V2 harvest on a single yield contract.
# 1. Reads provider list and checks for harvestable yield
# 2. Picks an approved router
# 3. Computes slippage-protected minRate from oracle prices
# 4. Submits the harvest transaction
# 5. Waits for confirmation
#
# The Harvest event is picked up by ContractEventPollerJob.
class HarvestV2Job < ApplicationJob
  queue_as :default
  limits_concurrency to: 1, key: ->(contract) { "harvest_v2:#{contract.id}" }, on_conflict: :discard

  retry_on EthTransactionClient::TransactionError, wait: :polynomially_longer, attempts: 1
  retry_on EthTransactionClient::ConfirmationTimeoutError, wait: 3.minutes, attempts: 1
  retry_on StandardError, wait: 5.minutes, attempts: 3
  discard_on ArgumentError

  WBTC_DECIMALS = 8
  SLIPPAGE_BPS = 500 # 5%
  RATE_SCALE = 10**18
  PROVIDER_STATUS_ACTIVE = 0
  PRICE_STALENESS_THRESHOLD = 2.minutes

  def perform(contract)
    @contract = contract

    logger.info "[HarvestV2Job] Starting V2 harvest for #{@contract.name} (#{@contract.address})"

    unless tx_client.address
      logger.warn "[HarvestV2Job] Harvester private key not configured, skipping"
      raise ArgumentError, "Harvester private key not configured"
    end

    providers = fetch_harvestable_providers
    if providers.empty?
      logger.info "[HarvestV2Job] No harvestable providers for #{@contract.name}, skipping"
      return
    end

    total_yield = providers.sum { |p| p[:yield_amount] }
    if total_yield.zero?
      logger.info "[HarvestV2Job] No yield available for #{@contract.name}, skipping"
      return
    end

    logger.info "[HarvestV2Job] Harvestable providers: #{providers.map { |p| p[:address] }}, total yield: #{total_yield}"

    router = pick_router
    min_rate = Rails.env.development? ? 1 : calculate_min_rate(total_yield)
    swap_data = Config.get("v2_harvest_swap_data") || "0x"

    logger.info "[HarvestV2Job] min_rate=#{min_rate}, router=#{router}"

    tx_hash = tx_client.harvest_v2(
      @contract.address,
      providers: providers.map { |p| p[:address] },
      min_rate:,
      router:,
      swap_data:
    )

    logger.info "[HarvestV2Job] V2 harvest tx submitted: #{tx_hash}"

    receipt = tx_client.wait_for_confirmation(tx_hash)
    logger.info "[HarvestV2Job] Confirmed in block #{receipt['blockNumber'].to_i(16)}"

    @contract.update!(last_harvest_at: Time.current)
    logger.info "[HarvestV2Job] Harvest completed for #{@contract.name}"
  rescue EthTransactionClient::TransactionError => e
    logger.error "[HarvestV2Job] Transaction failed for #{@contract.name}: #{e.message}"
    raise
  rescue StandardError => e
    logger.error "[HarvestV2Job] Error harvesting #{@contract.name}: #{e.message}"
    logger.error e.backtrace.first(5).join("\n")
    raise
  end

  private

  def fetch_harvestable_providers
    all_providers = tx_client.call_contract(@contract.address, "getProviders()")
    return [] unless all_providers&.any?

    all_providers.filter_map do |provider_address|
      status = tx_client.call_contract(@contract.address, "providerStatus(address)", provider_address).to_i
      next unless status == PROVIDER_STATUS_ACTIVE

      total_assets = tx_client.call_contract(provider_address, "totalAssets()").to_i
      total_deposited = tx_client.call_contract(provider_address, "totalDeposited()").to_i
      yield_amount = total_assets - total_deposited

      next if yield_amount <= 0

      { address: provider_address, yield_amount: }
    end
  end

  def pick_router
    routers = tx_client.call_contract(@contract.address, "getApprovedRouters()")
    raise ArgumentError, "No approved routers for #{@contract.name}" if routers.blank?

    routers.first
  end

  # minRate = minimum reward tokens per underlying token, scaled by 1e18.
  # wBTC has 8 decimals, stablecoin has @contract.decimals (6).
  # rate = (wbtc_per_stablecoin) * 1e18, with slippage.
  def calculate_min_rate(total_yield_raw)
    asset = @contract.underlying_asset
    rates = prices_client.exchange_rates_with_timestamps(["WBTC", asset])
    validate_price_freshness!(rates)

    wbtc_price = rates["WBTC"][:price]
    asset_price = rates[asset][:price]

    # How many wBTC (in 8-decimal units) per 1 stablecoin unit (in contract-decimals)?
    # price_ratio = asset_price / wbtc_price (USD per stablecoin / USD per wBTC)
    # But minRate is reward-per-underlying scaled by 1e18, in smallest units:
    # For 1 underlying unit (10^decimals), we get (asset_price/wbtc_price) * 10^WBTC_DECIMALS reward units.
    # minRate = (asset_price / wbtc_price) * (10^WBTC_DECIMALS / 10^decimals) * 1e18
    wbtc_per_underlying = (asset_price / wbtc_price) * (10**WBTC_DECIMALS).to_f / (10**@contract.decimals)
    raw_rate = (wbtc_per_underlying * RATE_SCALE).to_i

    min_rate = (raw_rate * (10_000 - SLIPPAGE_BPS) / 10_000)

    raise StandardError, "Calculated min_rate is zero — yield too small or price data stale" if min_rate <= 0

    min_rate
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
      private_key: ENV.fetch("HARVESTER_V2_PRIVATE_KEY"),
      rpc_url: Config.get("eth_rpc_url")
    )
  end
end
