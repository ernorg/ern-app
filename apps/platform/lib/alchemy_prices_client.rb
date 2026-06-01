# frozen_string_literal: true

require "net/http"
require "json"

# Client for fetching token prices from Alchemy Prices API
# https://docs.alchemy.com/reference/prices-api-quickstart
class AlchemyPricesClient
  class ApiError < StandardError; end

  BASE_URL = "https://api.g.alchemy.com/prices/v1"

  def initialize(api_key = nil)
    @api_key = api_key || default_api_key
  end

  # Fetch current price for a token by symbol
  # @param symbol [String] Token symbol (e.g., "BTC", "ETH")
  # @return [Float, nil] Token price in USD, or nil if not available
  def price_by_symbol(symbol)
    prices = prices_by_symbols([ symbol ])
    prices.dig(symbol, "price")
  end

  # Fetch current prices for multiple tokens by symbol
  # @param symbols [Array<String>] Array of token symbols
  # @return [Hash] Hash of symbol => { "price" => Float, "currency" => String }
  def prices_by_symbols(symbols)
    response = get_request("tokens/by-symbol", symbols: symbols)
    parse_prices_response(response)
  end

  # Fetch BTC price
  # @return [Float, nil] BTC price in USD
  def btc_price
    price_by_symbol("BTC")
  end

  # Fetch USD exchange rates for the supported tokens (WBTC, USDC, USDT)
  # @param symbols [Array<String>] Token symbols to fetch (default: WBTC, USDC, USDT)
  # @return [Hash] Hash of symbol => USD price (e.g. { "WBTC" => 105000.0, "USDC" => 1.0 })
  def exchange_rates(symbols = %w[WBTC USDC USDT])
    prices = prices_by_symbols(symbols)
    symbols.each_with_object({}) do |symbol, result|
      result[symbol] = prices.dig(symbol, "price")
    end
  end

  # Fetch USD exchange rates with timestamps for freshness validation
  # @param symbols [Array<String>] Token symbols to fetch (default: WBTC, USDC, USDT)
  # @return [Hash] Hash of symbol => { price: Float, last_updated_at: Time }
  def exchange_rates_with_timestamps(symbols = %w[WBTC USDC USDT])
    prices = prices_by_symbols(symbols)
    symbols.each_with_object({}) do |symbol, result|
      raw_ts = prices.dig(symbol, "last_updated_at")
      result[symbol] = {
        price: prices.dig(symbol, "price"),
        last_updated_at: raw_ts ? safe_parse_time(raw_ts) : nil
      }
    end
  end

  # Fetch historical daily prices for a token symbol.
  # Alchemy supports ~365 days per request; longer ranges are batched automatically.
  # @param symbol [String] Token symbol (e.g., "BTC")
  # @param start_date [Date] Start of the range
  # @param end_date [Date] End of the range
  # @param interval [String] Data interval (default: "1d")
  # @return [Array<Hash>] Array of { timestamp: String, value: Float } entries
  def historical_prices(symbol:, start_date:, end_date:, interval: "1d")
    all_points = []
    current_start = start_date

    while current_start <= end_date
      current_end = [current_start + MAX_DAYS_PER_BATCH, end_date].min
      points = post_request("tokens/historical", {
        symbol:,
        startTime: current_start.to_time.utc.iso8601,
        endTime: current_end.to_time.utc.iso8601,
        interval:
      })

      all_points.concat(points.fetch("data", []))
      current_start = current_end + 1.day
    end

    all_points
  end

  private

  MAX_DAYS_PER_BATCH = 365.days
  MAX_RETRIES = 6
  MAX_BACKOFF = 32 # seconds

  def get_request(path, params = {})
    uri = URI.parse("#{BASE_URL}/#{@api_key}/#{path}")
    uri.query = URI.encode_www_form(params) if params.any?

    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = true
    http.read_timeout = 5
    http.open_timeout = 2

    request = Net::HTTP::Get.new(uri.request_uri)
    request["Accept"] = "application/json"

    response = http.request(request)

    unless response.is_a?(Net::HTTPSuccess)
      raise ApiError, "Alchemy API error: #{response.code} - #{response.body}"
    end

    JSON.parse(response.body)
  rescue JSON::ParserError => e
    raise ApiError, "Invalid JSON response: #{e.message}"
  rescue Net::OpenTimeout, Net::ReadTimeout, Timeout::Error => e
    raise ApiError, "Request timeout: #{e.message}"
  rescue StandardError => e
    raise ApiError, "Request failed: #{e.message}"
  end

  # POST with exponential backoff + jitter, respecting Retry-After header.
  # https://www.alchemy.com/docs/reference/throughput
  def post_request(path, body)
    uri = URI.parse("#{BASE_URL}/#{@api_key}/#{path}")
    retries = 0

    loop do
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = true
      http.open_timeout = 5
      http.read_timeout = 30

      request = Net::HTTP::Post.new(uri.request_uri)
      request["Content-Type"] = "application/json"
      request.body = body.to_json

      response = http.request(request)

      if response.is_a?(Net::HTTPSuccess)
        return JSON.parse(response.body)
      elsif response.code == "429" && retries < MAX_RETRIES
        retries += 1
        retry_after = response["Retry-After"]&.to_f
        jitter = rand(0.0..1.0)
        backoff = [(2**retries) + jitter, MAX_BACKOFF].min
        wait = retry_after && retry_after > 0 ? [retry_after, backoff].max : backoff
        sleep(wait)
      else
        raise ApiError, "Alchemy API error: #{response.code} - #{response.body}"
      end
    end
  rescue JSON::ParserError => e
    raise ApiError, "Invalid JSON response: #{e.message}"
  rescue Net::OpenTimeout, Net::ReadTimeout, Timeout::Error => e
    raise ApiError, "Request timeout: #{e.message}"
  end

  def parse_prices_response(response)
    return {} unless response.is_a?(Hash) && response["data"].is_a?(Array)

    response["data"].each_with_object({}) do |token, result|
      symbol = token["symbol"]
      next unless symbol

      price_entry = token.dig("prices", 0)
      result[symbol] = {
        "price" => price_entry&.dig("value")&.to_f,
        "currency" => price_entry&.dig("currency") || "usd",
        "last_updated_at" => price_entry&.dig("lastUpdatedAt")
      }
    end
  end

  def safe_parse_time(raw_ts)
    Time.parse(raw_ts)
  rescue ArgumentError
    raise ApiError, "Unparseable timestamp from Alchemy API: #{raw_ts.inspect}"
  end

  def default_api_key
    ENV.fetch("ALCHEMY_API_KEY", nil)
  end
end
