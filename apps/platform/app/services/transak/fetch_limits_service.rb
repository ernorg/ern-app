# frozen_string_literal: true

require "json"
require "net/http"
require "uri"

module Transak
  class FetchLimitsService < ServiceBase
    PAYMENT_METHOD_MAP = {
      "card" => "credit_debit_card",
      "sepa" => "sepa_bank_transfer",
      "bank_transfer" => "gbp_bank_transfer",
      "pix" => "pix"
    }.freeze

    def initialize(currency_code:, base_currency_code:, payment_method:)
      @currency_code = currency_code.to_s.downcase
      @base_currency_code = base_currency_code.to_s.upcase
      @payment_method = payment_method.to_s.downcase
    end

    def call
      return failure(error: "Provider is not configured") if api_key.blank?
      return failure(error: "Unsupported payment method: #{@payment_method}") unless PAYMENT_METHOD_MAP.key?(@payment_method)

      transak_payment_method = PAYMENT_METHOD_MAP.fetch(@payment_method)

      uri = URI.parse("#{base_url}/api/v2/currencies/fiat-currencies")
      uri.query = URI.encode_www_form(apiKey: api_key)

      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 10) do |http|
        request = Net::HTTP::Get.new(uri)
        request["Accept"] = "application/json"
        http.request(request)
      end

      unless response.is_a?(Net::HTTPSuccess)
        return failure(error: "Transak fiat currencies API returned #{response.code}")
      end

      payload = JSON.parse(response.body)
      currencies = payload["response"]
      return failure(error: "Unexpected response format") unless currencies.is_a?(Array)

      fiat_entry = currencies.find { |c| c["symbol"].to_s.upcase == @base_currency_code }
      return failure(error: "Fiat currency #{@base_currency_code} not found") unless fiat_entry

      payment_options = Array(fiat_entry["paymentOptions"])
      payment_option = payment_options.find { |p| p["id"] == transak_payment_method }

      min_amount = payment_option&.fetch("minAmount", nil)
      max_amount = payment_option&.fetch("maxAmount", nil)

      success(
        min_buy_amount: safe_float(min_amount),
        max_buy_amount: safe_float(max_amount),
        min_sell_amount: safe_float(min_amount),
        max_sell_amount: safe_float(max_amount)
      )
    rescue JSON::ParserError => e
      Rails.logger.error("[Transak::FetchLimitsService] Invalid JSON: #{e.message}")
      failure(error: "Invalid JSON: #{e.message}")
    rescue Net::OpenTimeout, Net::ReadTimeout, SocketError, OpenSSL::SSL::SSLError, Errno::ECONNREFUSED => e
      Rails.logger.error("[Transak::FetchLimitsService] Network error: #{e.class} - #{e.message}")
      failure(error: "Network error: #{e.class} - #{e.message}")
    end

    private

    def api_key
      @api_key ||= ENV["TRANSAK_API_KEY"].to_s.strip
    end

    def base_url
      @base_url ||= ENV.fetch("TRANSAK_PARTNER_API_URL", "https://api.transak.com")
    end

    def safe_float(value)
      return nil if value.nil?

      Float(value)
    rescue ArgumentError, TypeError
      nil
    end
  end
end
