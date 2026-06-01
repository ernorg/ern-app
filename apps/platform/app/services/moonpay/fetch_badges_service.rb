# frozen_string_literal: true

require "json"
require "net/http"
require "uri"

module Moonpay
  class FetchBadgesService < ServiceBase
    def initialize(wallet_address:)
      @wallet_address = wallet_address.to_s.strip
    end

    def call
      secret_key = ENV["MOONPAY_SECRET_KEY"].to_s.strip

      if secret_key.blank?
        Rails.logger.error("[Moonpay::FetchBadgesService] MOONPAY_SECRET_KEY is not configured")
        return failure(error: "Provider is not configured")
      end

      if @wallet_address.blank?
        return failure(error: "Wallet address is required")
      end

      uri = URI.parse("https://api.moonpay.com/v3/customers/badges")
      uri.query = URI.encode_www_form(walletAddress: @wallet_address)

      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 10) do |http|
        request = Net::HTTP::Get.new(uri)
        request["Accept"] = "application/json"
        request["Authorization"] = "Api-Key #{secret_key}"
        http.request(request)
      end

      unless response.is_a?(Net::HTTPSuccess)
        return failure(error: "MoonPay badges API returned #{response.code}")
      end

      payload = JSON.parse(response.body)

      success(
        id_verified: payload["hasKyc"] == true,
        availability: payload["availability"].to_s
      )
    rescue JSON::ParserError => e
      Rails.logger.error("[Moonpay::FetchBadgesService] Invalid JSON: #{e.message}")
      failure(error: "Invalid response from MoonPay")
    rescue StandardError => e
      Rails.logger.error("[Moonpay::FetchBadgesService] #{e.class}: #{e.message}")
      failure(error: "Failed to fetch badges")
    end
  end
end
