# frozen_string_literal: true

module TrailingApy
  module YieldProviders
    # Fetches historical Aave V3 supply APY from two sources:
    #
    # 1. DefiLlama (yields.llama.fi) — free, no auth, no documented rate limit.
    #    Full history back to pool creation (~2022 for Aave V3).
    # 2. Aave GraphQL (api.v3.aave.com) — free, no auth, no documented rate limit.
    #    Limited to LAST_YEAR window (~365 days max).
    #
    # Both are cached for 1 day. At weekly computation cadence, total API calls
    # per run are ~2 (DefiLlama pools + chart) + 1 (Aave GraphQL) per asset.
    class Aave < Base
      GRAPHQL_ENDPOINT = "https://api.v3.aave.com/graphql"
      AAVE_MARKET = "0x87870Bca3F3fD6335C3F4ce8392D69350B4fA4E2"
      CHAIN_ID = 1
      CACHE_TTL = 1.day

      PRE_AAVE_FLAT_APY = BigDecimal("0.055")
      AAVE_LAUNCH_DATE = Date.new(2020, 1, 1)

      UNDERLYING_TOKENS = {
        "USDC" => "0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48",
        "USDT" => "0xdAC17F958D2ee523a2206206994597C13D831ec7"
      }.freeze

      def provider_name = "aave"

      def current_apy(asset:)
        result = AaveApyService.call
        return 0.0 unless result.success?

        result.apy_data.dig(asset, :gross_apy) || 0.0
      end

      def weekly_apy_series(asset:, from_date:, to_date:)
        token_address = UNDERLYING_TOKENS.fetch(asset.upcase) do
          raise ArgumentError, "Unsupported asset: #{asset}"
        end

        weeks = weeks_between(from_date, to_date)
        daily_apys = fetch_daily_apys(token_address, asset, from_date, to_date)

        weeks.map do |week_start|
          week_end = week_start + 6.days
          apy = if week_start < AAVE_LAUNCH_DATE
                  PRE_AAVE_FLAT_APY
          else
                  average_apy_for_period(daily_apys, week_start, week_end)
          end
          { week_start:, apy: }
        end
      end

      private

      def fetch_daily_apys(token_address, asset, from_date, to_date)
        effective_from = [from_date, AAVE_LAUNCH_DATE].max
        return [] if effective_from > to_date

        cache_key = "trailing_apy:aave:#{token_address}:#{effective_from.iso8601}:#{to_date.iso8601}"
        Rails.cache.fetch(cache_key, expires_in: CACHE_TTL) do
          defillama_data = fetch_from_defillama(asset)
          graphql_data = fetch_from_graphql(token_address)
          merge_data_sources(defillama_data, graphql_data)
        end
      end

      # DefiLlama provides full history back to pool creation (~2022 for V3).
      # Returns daily APY as decimals (e.g. 0.05 = 5%).
      def fetch_from_defillama(asset)
        uri = URI("https://yields.llama.fi/pools")
        response = Net::HTTP.get_response(uri)
        return [] unless response.is_a?(Net::HTTPSuccess)

        pools = JSON.parse(response.body)["data"] || []
        aave_pool = pools.find do |p|
          p["project"] == "aave-v3" &&
            p["symbol"]&.upcase&.include?(asset.upcase) &&
            p["chain"] == "Ethereum"
        end

        return [] unless aave_pool

        pool_id = aave_pool["pool"]
        fetch_pool_history(pool_id)
      rescue StandardError => e
        Rails.logger.warn("DefiLlama Aave fetch failed: #{e.message}")
        []
      end

      def fetch_pool_history(pool_id)
        uri = URI("https://yields.llama.fi/chart/#{pool_id}")
        response = Net::HTTP.get_response(uri)
        return [] unless response.is_a?(Net::HTTPSuccess)

        data = JSON.parse(response.body)["data"] || []

        data.filter_map do |point|
          date = Date.parse(point["timestamp"])
          apy_pct = point["apy"]
          next unless apy_pct

          { date:, apy: BigDecimal(apy_pct.to_s) / 100 }
        end
      rescue StandardError => e
        Rails.logger.warn("DefiLlama pool history fetch failed: #{e.message}")
        []
      end

      # Aave GraphQL only returns the last ~365 days (LAST_YEAR is the max window).
      def fetch_from_graphql(token_address)
        query = <<~GRAPHQL
          query SupplyAPYHistory($request: SupplyAPYHistoryRequest!) {
            value: supplyAPYHistory(request: $request) {
              avgRate { value }
              date
            }
          }
        GRAPHQL

        body = {
          operationName: "SupplyAPYHistory",
          query:,
          variables: {
            request: {
              chainId: CHAIN_ID,
              market: AAVE_MARKET,
              underlyingToken: token_address,
              window: "LAST_YEAR"
            }
          }
        }

        uri = URI(GRAPHQL_ENDPOINT)
        req = Net::HTTP::Post.new(uri, "Content-Type" => "application/json")
        req.body = body.to_json

        response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https",
                                                        open_timeout: 5, read_timeout: 10) do |http|
          http.request(req)
        end

        return [] unless response.is_a?(Net::HTTPSuccess)

        data = JSON.parse(response.body)
        samples = data.dig("data", "value") || []

        samples.filter_map do |sample|
          date = Date.parse(sample["date"])
          raw_value = sample.dig("avgRate", "value")
          next unless raw_value

          { date:, apy: BigDecimal(raw_value) }
        end
      rescue StandardError => e
        Rails.logger.warn("Aave GraphQL fetch failed: #{e.message}")
        []
      end

      # Merge: DefiLlama for bulk history, Aave GraphQL wins for recent dates (more accurate).
      def merge_data_sources(defillama_data, graphql_data)
        by_date = {}
        defillama_data.each { |d| by_date[d[:date]] = d }
        graphql_data.each { |d| by_date[d[:date]] = d }
        by_date.values.sort_by { |d| d[:date] }
      end

      def average_apy_for_period(daily_apys, from, to)
        matching = daily_apys.select { |d| d[:date] >= from && d[:date] <= to }
        return PRE_AAVE_FLAT_APY if matching.empty?

        matching.sum { |d| d[:apy] } / matching.size
      end
    end
  end
end
