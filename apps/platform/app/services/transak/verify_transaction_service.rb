# frozen_string_literal: true

require "json"
require "net/http"
require "uri"

module Transak
  class VerifyTransactionService < ServiceBase
    UUID_FORMAT = /\A[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\z/i

    def initialize(transaction_id:)
      @transaction_id = transaction_id.to_s.strip
    end

    def call
      return failure(error: "Transaction ID is required") if @transaction_id.blank?
      return failure(error: "Transaction ID is not a valid UUID") unless UUID_FORMAT.match?(@transaction_id)

      token_result = Transak::AccessTokenService.call
      return failure(error: "Failed to fetch access token") if token_result.failed?

      uri = URI.parse("#{base_url}/partners/api/v2/order/#{@transaction_id}")

      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 10) do |http|
        request = Net::HTTP::Get.new(uri)
        request["Accept"] = "application/json"
        request["access-token"] = token_result.access_token
        http.request(request)
      end

      unless response.is_a?(Net::HTTPSuccess)
        return failure(error: "Transak order API returned #{response.code}")
      end

      payload = JSON.parse(response.body)
      data = payload["data"]

      return failure(error: "Unexpected API response format") if data.nil?

      success(
        transaction_id: data["_id"].to_s,
        status: data["status"].to_s,
        base_currency_code: data["cryptoCurrency"].to_s.downcase,
        base_currency_amount: data["cryptoAmount"].to_s,
        deposit_wallet_address: nil,
        deposit_wallet_address_tag: nil
      )
    rescue JSON::ParserError => e
      Rails.logger.error("[Transak::VerifyTransactionService] Invalid JSON: #{e.message}")
      failure(error: "Invalid JSON: #{e.message}")
    rescue Net::OpenTimeout, Net::ReadTimeout, SocketError, OpenSSL::SSL::SSLError, Errno::ECONNREFUSED => e
      Rails.logger.error("[Transak::VerifyTransactionService] Network error: #{e.class} - #{e.message}")
      failure(error: "Network error: #{e.class} - #{e.message}")
    end

    private

    def base_url
      @base_url ||= ENV.fetch("TRANSAK_PARTNER_API_URL", "https://api.transak.com")
    end
  end
end
