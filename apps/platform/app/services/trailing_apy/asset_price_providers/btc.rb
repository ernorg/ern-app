# frozen_string_literal: true

module TrailingApy
  module AssetPriceProviders
    # Fetches historical and current BTC prices from Alchemy Prices API.
    #
    # Source: api.g.alchemy.com — requires ALCHEMY_API_KEY env var.
    # Rate limits depend on plan (free tier: ~300 CU/s). Each historical
    # request covers up to 365 days; longer periods are batched by year.
    #
    # Cached for 1 day (historical) and 1 hour (current price).
    # At weekly computation cadence: ~1 request per year of lookback + 1 for
    # current price per asset. A 10y backtest = ~10 requests (cached after first run).
    class Btc < Base
      CACHE_TTL = 1.day

      def asset_name = "BTC"

      def current_price
        cache_key = "trailing_apy:btc:current_price"
        Rails.cache.fetch(cache_key, expires_in: 1.hour) do
          BigDecimal(client.btc_price.to_s)
        end
      end

      def weekly_prices(from_date:, to_date:)
        daily_prices = fetch_daily_prices(from_date, to_date)
        weeks = weeks_between(from_date, to_date)

        weeks.map do |week_start|
          week_end = week_start + 6.days
          price = average_price_for_period(daily_prices, week_start, week_end)
          { week_start:, price: }
        end
      end

      private

      def client
        @client ||= AlchemyPricesClient.new
      end

      def fetch_daily_prices(from_date, to_date)
        cache_key = "trailing_apy:btc:daily:#{from_date.iso8601}:#{to_date.iso8601}"

        Rails.cache.fetch(cache_key, expires_in: CACHE_TTL) do
          points = client.historical_prices(symbol: "BTC", start_date: from_date, end_date: to_date)

          points.filter_map do |point|
            date = Date.parse(point["timestamp"]) rescue next
            value = point["value"]&.to_f
            next unless value && value > 0

            { date:, price: BigDecimal(value.to_s) }
          end
        end
      rescue StandardError => e
        Rails.logger.warn("BTC price fetch failed: #{e.message}")
        []
      end

      def average_price_for_period(daily_prices, from, to)
        matching = daily_prices.select { |d| d[:date] >= from && d[:date] <= to }
        return BigDecimal("0") if matching.empty?

        matching.sum { |d| d[:price] } / matching.size
      end
    end
  end
end
