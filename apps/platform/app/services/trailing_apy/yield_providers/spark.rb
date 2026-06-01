# frozen_string_literal: true

module TrailingApy
  module YieldProviders
    # Fetches historical Spark (SparkLend) supply APY from DefiLlama.
    #
    # Source: yields.llama.fi — free, no auth, no documented rate limit.
    # Full history back to pool creation (~Aug 2023 for Spark on Ethereum).
    # Pre-Spark periods fall back to Aave APY (Spark is an Aave V3 fork).
    #
    # Cached for 1 day. At weekly computation cadence: ~2 API calls per asset
    # (DefiLlama pools list + chart).
    class Spark < Base
      CACHE_TTL = 1.day

      # Spark launched on Ethereum mainnet mid-2023
      SPARK_LAUNCH_DATE = Date.new(2023, 8, 1)

      def provider_name = "spark"

      def current_apy(asset:)
        Rails.cache.fetch("live_spark_apy:#{asset}", expires_in: 1.hour) do
          fetch_current_from_defillama(asset)
        end
      end

      def weekly_apy_series(asset:, from_date:, to_date:)
        weeks = weeks_between(from_date, to_date)
        daily_apys = fetch_daily_apys(asset, from_date, to_date)

        pre_spark_weeks, spark_weeks = weeks.partition { |w| w < SPARK_LAUNCH_DATE }

        aave_series = if pre_spark_weeks.any?
                        aave_fallback = TrailingApy::YieldProviders::Aave.new
                        aave_fallback.weekly_apy_series(asset:, from_date: pre_spark_weeks.first, to_date: pre_spark_weeks.last + 6.days)
                                    .index_by { |e| e[:week_start] }
        else
                        {}
        end

        pre_spark_results = pre_spark_weeks.map do |week_start|
          apy = aave_series.dig(week_start, :apy) || BigDecimal("0.055")
          { week_start:, apy: }
        end

        spark_results = spark_weeks.map do |week_start|
          week_end = week_start + 6.days
          apy = average_apy_for_period(daily_apys, week_start, week_end)
          { week_start:, apy: }
        end

        pre_spark_results + spark_results
      end

      private

      def fetch_current_from_defillama(asset)
        uri = URI("https://yields.llama.fi/pools")
        response = Net::HTTP.get_response(uri)
        return 0.0 unless response.is_a?(Net::HTTPSuccess)

        pools = JSON.parse(response.body)["data"] || []
        spark_pool = pools.find do |p|
          p["project"] == "spark-lending" &&
            p["symbol"]&.upcase&.include?(asset.upcase) &&
            p["chain"] == "Ethereum"
        end

        spark_pool&.dig("apy")&.to_f&.round(4) || 0.0
      rescue StandardError => e
        Rails.logger.warn("DefiLlama Spark current APY fetch failed: #{e.message}")
        0.0
      end

      def fetch_daily_apys(asset, from_date, to_date)
        effective_from = [from_date, SPARK_LAUNCH_DATE].max
        return [] if effective_from > to_date

        cache_key = "trailing_apy:spark:#{asset}:#{effective_from.iso8601}:#{to_date.iso8601}"
        Rails.cache.fetch(cache_key, expires_in: CACHE_TTL) do
          fetch_from_defillama(asset)
        end
      end

      def fetch_from_defillama(asset)
        uri = URI("https://yields.llama.fi/pools")
        response = Net::HTTP.get_response(uri)
        return [] unless response.is_a?(Net::HTTPSuccess)

        pools = JSON.parse(response.body)["data"] || []
        spark_pool = pools.find do |p|
          p["project"] == "spark-lending" &&
            p["symbol"]&.upcase&.include?(asset.upcase) &&
            p["chain"] == "Ethereum"
        end

        return [] unless spark_pool

        pool_id = spark_pool["pool"]
        fetch_pool_history(pool_id)
      rescue StandardError => e
        Rails.logger.warn("DefiLlama Spark fetch failed: #{e.message}")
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
        rescue ArgumentError
          next
        end
      rescue StandardError => e
        Rails.logger.warn("DefiLlama Spark chart fetch failed: #{e.message}")
        []
      end

      def average_apy_for_period(daily_apys, from, to)
        matching = daily_apys.select { |d| d[:date] >= from && d[:date] <= to }
        return BigDecimal("0.055") if matching.empty?

        matching.sum { |d| d[:apy] } / matching.size
      end
    end
  end
end
