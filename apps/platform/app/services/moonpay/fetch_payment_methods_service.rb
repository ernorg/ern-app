# frozen_string_literal: true

require "json"
require "net/http"
require "uri"

module Moonpay
  class FetchPaymentMethodsService < ServiceBase
    FALLBACK_METHODS = [
      { id: "card", name: "Debit or Credit Card", estimated_time: "~5 min" },
      { id: "sepa", name: "SEPA Transfer", estimated_time: "1-2 business days" }
    ].freeze

    SUPPORTED_IDS = %w[card sepa bank_transfer pix].to_set.freeze

    NORMALIZED_ID_MAP = {
      "credit_debit_card" => "card",
      "sepa_bank_transfer" => "sepa",
      "sepa_open_banking_transfer" => "sepa",
      "apple_pay" => "card",
      "google_pay" => "card",
      "gbp_bank_transfer" => "bank_transfer",
      "pix_instant_payment" => "pix"
    }.freeze

    def initialize(country_code:, currency_code:)
      @country_code = country_code.to_s.upcase
      @currency_code = currency_code.to_s.downcase
    end

    def call
      api_key = ENV["MOONPAY_PUBLISHABLE_API_KEY"].to_s.strip
      if api_key.blank?
        Rails.logger.error("[Moonpay::FetchPaymentMethodsService] MOONPAY_PUBLISHABLE_API_KEY is not configured")
        return success(payment_methods: FALLBACK_METHODS)
      end

      uri = URI.parse("https://api.moonpay.com/v4/payment_method/config")
      uri.query = URI.encode_www_form(
        apiKey: api_key,
        baseCurrencyCode: @currency_code,
        countryCode: @country_code
      )

      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 10) do |http|
        request = Net::HTTP::Get.new(uri)
        request["Accept"] = "application/json"
        http.request(request)
      end

      unless response.is_a?(Net::HTTPSuccess)
        Rails.logger.warn("[Moonpay::FetchPaymentMethodsService] API returned #{response.code}, using fallback")
        return success(payment_methods: FALLBACK_METHODS)
      end

      payload = JSON.parse(response.body)
      methods = normalize_payment_methods(payload)

      if methods.empty?
        return success(payment_methods: FALLBACK_METHODS)
      end

      success(payment_methods: methods)
    rescue JSON::ParserError => e
      Rails.logger.error("[Moonpay::FetchPaymentMethodsService] Invalid JSON: #{e.message}")
      success(payment_methods: FALLBACK_METHODS)
    rescue StandardError => e
      Rails.logger.error("[Moonpay::FetchPaymentMethodsService] #{e.class}: #{e.message}")
      success(payment_methods: FALLBACK_METHODS)
    end

    private

    def normalize_payment_methods(payload)
      items = payload.is_a?(Array) ? payload : Array(payload["paymentMethods"])
      seen = Set.new

      items.filter_map do |item|
        next unless item.is_a?(Hash)

        raw_id = item["paymentMethod"].to_s.presence || item["type"].to_s.presence
        next if raw_id.blank?

        normalized_id = NORMALIZED_ID_MAP.fetch(raw_id, raw_id)
        next unless SUPPORTED_IDS.include?(normalized_id)
        next if seen.include?(normalized_id)

        seen.add(normalized_id)

        {
          id: normalized_id,
          name: item["name"].to_s.presence || humanize_id(normalized_id),
          estimated_time: item["estimatedTime"].to_s.presence || estimated_time_fallback(normalized_id)
        }
      end
    end

    def humanize_id(id)
      id.tr("_", " ").titleize
    end

    def estimated_time_fallback(id)
      case id
      when "card" then "~5 min"
      when "sepa" then "1-2 business days"
      when "bank_transfer" then "1 business day"
      when "pix" then "~5 min"
      else "Varies"
      end
    end
  end
end
