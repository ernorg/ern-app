# frozen_string_literal: true

require "json"
require "net/http"
require "uri"

module Moonpay
  class VerifyTransactionService < ServiceBase
    SELL_ENDPOINT = "https://api.moonpay.com/v3/sell_transactions"
    UUID_FORMAT = /\A[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\z/i

    def initialize(transaction_id:)
      @transaction_id = transaction_id.to_s.strip
    end

    def call
      secret_key = ENV["MOONPAY_SECRET_KEY"].to_s.strip

      if secret_key.blank?
        Rails.logger.error("[Moonpay::VerifyTransactionService] MOONPAY_SECRET_KEY is not configured")
        return failure(error: "Provider is not configured")
      end

      if @transaction_id.blank?
        return failure(error: "Transaction ID is required")
      end

      unless UUID_FORMAT.match?(@transaction_id)
        return failure(error: "Transaction ID is not a valid UUID")
      end

      uri = URI.parse("#{SELL_ENDPOINT}/#{@transaction_id}")

      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 10) do |http|
        request = Net::HTTP::Get.new(uri)
        request["Accept"] = "application/json"
        request["Authorization"] = "Api-Key #{secret_key}"
        http.request(request)
      end

      unless response.is_a?(Net::HTTPSuccess)
        Rails.logger.warn("[Moonpay::VerifyTransactionService] API returned #{response.code} for transaction #{@transaction_id}")
        return failure(error: "Transaction not found or not accessible")
      end

      payload = JSON.parse(response.body)

      deposit_wallet = payload.dig("depositWallet", "walletAddress").to_s.presence
      unless deposit_wallet
        return failure(error: "No deposit wallet found for this transaction")
      end

      success(
        transaction_id: payload["id"].to_s,
        status: payload["status"].to_s,
        base_currency_code: payload.dig("baseCurrency", "code").to_s,
        base_currency_amount: payload["baseCurrencyAmount"].to_s,
        deposit_wallet_address: deposit_wallet,
        deposit_wallet_address_tag: payload.dig("depositWallet", "walletAddressTag").to_s.presence
      )
    rescue JSON::ParserError => e
      Rails.logger.error("[Moonpay::VerifyTransactionService] Invalid JSON: #{e.message}")
      failure(error: "Invalid response from MoonPay")
    rescue StandardError => e
      Rails.logger.error("[Moonpay::VerifyTransactionService] #{e.class}: #{e.message}")
      failure(error: "Failed to verify transaction")
    end
  end
end
