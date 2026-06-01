# frozen_string_literal: true

require "net/http"
require "json"

# Client for making Ethereum JSON-RPC calls
class EthRpcClient
  class Error < StandardError; end
  class HttpError < Error; end
  class RpcError < Error
    attr_reader :code, :data

    def initialize(message, code: nil, data: nil)
      @code = code
      @data = data
      super(message)
    end
  end

  def initialize(rpc_url = nil)
    @rpc_url = (rpc_url || default_rpc_url).to_s.strip
    raise ArgumentError, "RPC URL is required" if @rpc_url.empty?
  end

  def call(method, params = [])
    uri = URI.parse(@rpc_url)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = uri.scheme == "https"
    http.read_timeout = 30
    http.open_timeout = 10

    request = Net::HTTP::Post.new(uri.request_uri)
    request["Content-Type"] = "application/json"
    request.body = {
      jsonrpc: "2.0",
      method:,
      params:,
      id: 1
    }.to_json

    response = http.request(request)

    raise HttpError, "HTTP #{response.code}: #{response.message}" unless response.is_a?(Net::HTTPSuccess)

    parsed = JSON.parse(response.body)

    if (error = parsed["error"])
      raise RpcError.new(
        "RPC error on #{method}: #{error['message']}",
        code: error["code"],
        data: error["data"]
      )
    end

    parsed
  end

  # Batch multiple JSON-RPC calls into a single HTTP request
  # @param calls [Array<Hash>] Array of { method:, params: } hashes
  # @param batch_size [Integer] Maximum calls per batch (default 100, some providers limit this)
  # @return [Array<Hash>] Array of responses in the same order as calls
  def batch_call(calls, batch_size: 100)
    return [] if calls.empty?

    results = []

    calls.each_slice(batch_size) do |batch|
      batch_results = execute_batch(batch)
      results.concat(batch_results)
    end

    results
  end

  private

  def execute_batch(calls)
    uri = URI.parse(@rpc_url)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = uri.scheme == "https"
    http.read_timeout = 60
    http.open_timeout = 10

    request = Net::HTTP::Post.new(uri.request_uri)
    request["Content-Type"] = "application/json"

    # Build batch request with sequential IDs
    batch_body = calls.each_with_index.map do |call, index|
      {
        jsonrpc: "2.0",
        method: call[:method],
        params: call[:params] || [],
        id: index
      }
    end

    request.body = batch_body.to_json
    response = http.request(request)

    raise HttpError, "HTTP #{response.code}: #{response.message}" unless response.is_a?(Net::HTTPSuccess)

    parsed = JSON.parse(response.body)
    sorted = parsed.sort_by { |r| r["id"] }

    # Check each response in the batch for errors
    sorted.each_with_index do |result, index|
      if (error = result["error"])
        method = calls[index][:method]
        raise RpcError.new(
          "RPC error on #{method} (batch item #{index}): #{error['message']}",
          code: error["code"],
          data: error["data"]
        )
      end
    end

    sorted
  end

  def default_rpc_url
    Config.get("eth_rpc_url") || ENV.fetch("ETH_RPC_URL", nil)
  end
end
