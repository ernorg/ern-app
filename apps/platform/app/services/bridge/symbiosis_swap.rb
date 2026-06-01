# frozen_string_literal: true

class Bridge::SymbiosisSwap < ServiceBase
  PROVIDER_NAME = "symbiosis"
  API_BASE_URL = "https://api.symbiosis.finance/crosschain"
  PARTNER_ID = ENV.fetch("SYMBIOSIS_PARTNER_ID", "ern")

  def initialize(payload)
    @payload = payload
  end

  def call
    uri = URI.parse("#{API_BASE_URL}/v1/swap")
    http_request = Net::HTTP::Post.new(uri)
    http_request["Content-Type"] = "application/json"
    http_request["X-Partner-Id"] = PARTNER_ID
    http_request.body = @payload.is_a?(String) ? @payload : @payload.to_json

    response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 10, read_timeout: 30) do |http|
      http.request(http_request)
    end

    parsed = JSON.parse(response.body)
    status = response.code.to_i

    if status >= 200 && status < 300
      success(provider: "symbiosis", status:, body: parsed)
    else
      failure(provider: "symbiosis", status:, body: parsed)
    end
  rescue Net::OpenTimeout, Net::ReadTimeout => e
    Rails.logger.error "[Bridge::SymbiosisSwap] Timeout: #{e.message}"
    failure(provider: "symbiosis", status: 504, body: { "error" => "Upstream timeout" })
  rescue JSON::ParserError
    Rails.logger.error "[Bridge::SymbiosisSwap] Invalid JSON response: #{response.body.truncate(500)}"
    failure(provider: PROVIDER_NAME, status: 502, body: { "error" => "Invalid upstream response" })
  rescue StandardError => e
    Rails.logger.error "[Bridge::SymbiosisSwap] Error: #{e.message}"
    failure(provider: "symbiosis", status: 502, body: { "error" => "Upstream request failed" })
  end
end
