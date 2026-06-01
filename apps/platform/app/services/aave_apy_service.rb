# frozen_string_literal: true

# Fetches current supply APY from Aave V3 GraphQL API and applies the protocol fee.
# Server-side equivalent of app/frontend/lib/supply-apy.ts.
class AaveApyService < ServiceBase
  GRAPHQL_ENDPOINT = "https://api.v3.aave.com/graphql"
  CACHE_TTL = 1.hour

  MARKETS_QUERY = <<~GRAPHQL
    query GetEthereumMarketsApy {
      markets(request: { chainIds: [1] }) {
        name
        reserves {
          underlyingToken { symbol }
          supplyInfo { apy { value } }
        }
      }
    }
  GRAPHQL

  def call
    cached = Rails.cache.fetch("aave_apy:current", expires_in: CACHE_TTL) do
      { data: fetch_from_api, fetched_at: Time.current.iso8601 }
    end

    fee_pct = Config.get_int("yield_fee_percentage", default: 10)
    fee_multiplier = (100 - fee_pct).to_f / 100

    result = cached[:data].except("average").transform_values do |raw_apy|
      {
        gross_apy: raw_apy.round(4),
        net_apy: (raw_apy * fee_multiplier).round(4),
        fee_pct:
      }
    end

    success(apy_data: result, last_updated: cached[:fetched_at])
  rescue StandardError => e
    failure(error: "Failed to fetch Aave APY: #{e.message}")
  end

  private

  def fetch_from_api
    uri = URI(GRAPHQL_ENDPOINT)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = true
    http.open_timeout = 5
    http.read_timeout = 10

    request = Net::HTTP::Post.new(uri.request_uri)
    request["Content-Type"] = "application/json"
    request.body = { query: MARKETS_QUERY }.to_json

    response = http.request(request)

    raise "Aave API request failed: #{response.code}" unless response.is_a?(Net::HTTPSuccess)

    json = JSON.parse(response.body)
    markets = json.dig("data", "markets") || []
    main_market = markets.find { |m| m["name"] == "AaveV3Ethereum" }

    raise "Ethereum market not found" unless main_market

    reserves = main_market["reserves"]
    usdc_apy = find_reserve_apy(reserves, "USDC")
    usdt_apy = find_reserve_apy(reserves, "USDT")

    valid = [usdc_apy, usdt_apy].select(&:positive?)
    average = valid.empty? ? 0.0 : valid.sum / valid.size

    {
      "USDC" => usdc_apy,
      "USDT" => usdt_apy,
      "average" => average
    }
  end

  def find_reserve_apy(reserves, symbol)
    reserve = reserves.find { |r| r.dig("underlyingToken", "symbol") == symbol }
    return 0.0 unless reserve

    raw = reserve.dig("supplyInfo", "apy", "value").to_f
    (raw * 100).round(4)
  end
end
