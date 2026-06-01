# frozen_string_literal: true

require "json"
require "net/http"
require "uri"

module Transak
  class FetchPaymentMethodsService < ServiceBase
    NORMALIZED_ID_MAP = {
      "credit_debit_card" => "card",
      "sepa_bank_transfer" => "sepa",
      "sepa_open_banking_transfer" => "sepa",
      "apple_pay" => "card",
      "google_pay" => "card",
      "gbp_bank_transfer" => "bank_transfer",
      "pix" => "pix"
    }.freeze

    SUPPORTED_IDS = %w[card sepa bank_transfer pix].to_set.freeze

    def initialize(country_code:, currency_code:)
      @country_code = country_code.to_s.upcase
      @currency_code = currency_code.to_s.upcase
    end

    def call
      return failure(error: "Provider is not configured") if api_key.blank?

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

      fiat_entry = currencies.find { |c| c["symbol"].to_s.upcase == @currency_code }
      return failure(error: "Fiat currency #{@currency_code} not found") unless fiat_entry

      methods = normalize_payment_methods(Array(fiat_entry["paymentOptions"]))

      success(payment_methods: methods)
    rescue JSON::ParserError => e
      Rails.logger.error("[Transak::FetchPaymentMethodsService] Invalid JSON: #{e.message}")
      failure(error: "Invalid JSON: #{e.message}")
    rescue Net::OpenTimeout, Net::ReadTimeout, SocketError, OpenSSL::SSL::SSLError, Errno::ECONNREFUSED => e
      Rails.logger.error("[Transak::FetchPaymentMethodsService] Network error: #{e.class} - #{e.message}")
      failure(error: "Network error: #{e.class} - #{e.message}")
    end

    private

    def normalize_payment_methods(options)
      seen = Set.new

      options.filter_map do |option|
        raw_id = option["id"].to_s.presence
        next if raw_id.blank?

        normalized_id = NORMALIZED_ID_MAP.fetch(raw_id, raw_id)
        next unless SUPPORTED_IDS.include?(normalized_id)
        next if seen.include?(normalized_id)

        seen.add(normalized_id)

        {
          id: normalized_id,
          name: option["name"].to_s.presence || normalized_id.tr("_", " ").titleize,
          estimated_time: estimated_time_fallback(normalized_id)
        }
      end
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

    def api_key
      @api_key ||= ENV["TRANSAK_API_KEY"].to_s.strip
    end

    def base_url
      @base_url ||= ENV.fetch("TRANSAK_PARTNER_API_URL", "https://api.transak.com")
    end
  end
end
