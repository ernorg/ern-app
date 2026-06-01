# frozen_string_literal: true

require "json"
require "net/http"
require "uri"

module Moonpay
  class FetchLimitsService < ServiceBase
    MOONPAY_PAYMENT_METHOD_MAP = {
      "card" => "credit_debit_card",
      "sepa" => "sepa_bank_transfer",
      "bank_transfer" => "gbp_bank_transfer",
      "pix" => "pix_instant_payment"
    }.freeze

    def initialize(currency_code:, base_currency_code:, payment_method:)
      @currency_code = currency_code.to_s.downcase
      @base_currency_code = base_currency_code.to_s.downcase
      @payment_method = payment_method.to_s.downcase
    end

    def call
      if api_key.blank?
        Rails.logger.error("[Moonpay::FetchLimitsService] MOONPAY_PUBLISHABLE_API_KEY is not configured")
        return failure(error: "Provider is not configured")
      end

      unless MOONPAY_PAYMENT_METHOD_MAP.key?(@payment_method)
        return failure(error: "Unsupported payment method: #{@payment_method}")
      end

      moonpay_payment_method = MOONPAY_PAYMENT_METHOD_MAP.fetch(@payment_method)

      uri = URI.parse("https://api.moonpay.com/v3/currencies/#{@currency_code}/limits")
      uri.query = URI.encode_www_form(
        apiKey: api_key,
        baseCurrencyCode: @base_currency_code,
        paymentMethod: moonpay_payment_method
      )

      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 10) do |http|
        request = Net::HTTP::Get.new(uri)
        request["Accept"] = "application/json"
        http.request(request)
      end

      unless response.is_a?(Net::HTTPSuccess)
        return failure(error: "MoonPay limits API returned #{response.code}")
      end

      payload = JSON.parse(response.body)

      base = payload["baseCurrency"] || {}

      limits = {
        min_buy_amount: base["minBuyAmount"] || payload["minBuyAmount"],
        max_buy_amount: base["maxBuyAmount"] || payload["maxBuyAmount"],
        min_sell_amount: base["minSellAmount"] || payload["minSellAmount"],
        max_sell_amount: base["maxSellAmount"] || payload["maxSellAmount"]
      }

      success(
        min_buy_amount: safe_float(limits[:min_buy_amount]),
        max_buy_amount: safe_float(limits[:max_buy_amount]),
        min_sell_amount: safe_float(limits[:min_sell_amount]),
        max_sell_amount: safe_float(limits[:max_sell_amount])
      )
    rescue JSON::ParserError => e
      Rails.logger.error("[Moonpay::FetchLimitsService] Invalid JSON: #{e.message}")
      failure(error: "Invalid response from MoonPay")
    rescue StandardError => e
      Rails.logger.error("[Moonpay::FetchLimitsService] #{e.class}: #{e.message}")
      failure(error: "Failed to fetch limits")
    end

    private

    def api_key
      @api_key ||= ENV["MOONPAY_PUBLISHABLE_API_KEY"].to_s.strip
    end

    def safe_float(value)
      return nil if value.nil?

      Float(value)
    rescue ArgumentError, TypeError
      nil
    end
  end
end
