# frozen_string_literal: true

require "json"
require "net/http"
require "uri"

module Moonpay
  class FetchCountriesService < ServiceBase
    MOONPAY_COUNTRIES_URL = "https://api.moonpay.com/v3/countries"

    def call
      response = Net::HTTP.start("api.moonpay.com", 443, use_ssl: true, open_timeout: 5, read_timeout: 10) do |http|
        request = Net::HTTP::Get.new(URI(MOONPAY_COUNTRIES_URL))
        request["Accept"] = "application/json"
        http.request(request)
      end

      unless response.is_a?(Net::HTTPSuccess)
        Rails.logger.warn("[Moonpay::FetchCountriesService] API returned #{response.code}")
        return failure(error: "MoonPay countries API returned #{response.code}")
      end

      payload = JSON.parse(response.body)
      return failure(error: "Unexpected response format") unless payload.is_a?(Array)

      countries = payload.filter_map do |item|
        next unless item.is_a?(Hash)
        next unless item["isBuyAllowed"] == true || item["isSellAllowed"] == true

        code = item["alpha2"].to_s.strip
        name = item["name"].to_s.strip
        next if code.blank? || name.blank?

        { code:, name: }
      end

      countries.sort_by! { |c| c[:name] }

      success(countries:)
    rescue JSON::ParserError => e
      Rails.logger.error("[Moonpay::FetchCountriesService] Invalid JSON: #{e.message}")
      failure(error: "Invalid response from MoonPay")
    rescue StandardError => e
      Rails.logger.error("[Moonpay::FetchCountriesService] #{e.class}: #{e.message}")
      failure(error: "Failed to fetch countries")
    end
  end
end
