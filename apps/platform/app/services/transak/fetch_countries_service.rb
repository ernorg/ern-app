# frozen_string_literal: true

require "json"
require "net/http"
require "uri"

module Transak
  class FetchCountriesService < ServiceBase
    def call
      uri = URI.parse("#{base_url}/api/v2/countries")

      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 10) do |http|
        request = Net::HTTP::Get.new(uri)
        request["Accept"] = "application/json"
        http.request(request)
      end

      unless response.is_a?(Net::HTTPSuccess)
        return failure(error: "Transak countries API returned #{response.code}")
      end

      payload = JSON.parse(response.body)
      items = payload["response"]
      return failure(error: "Unexpected response format") unless items.is_a?(Array)

      countries = items.filter_map do |item|
        next unless item.is_a?(Hash)
        next unless item["isAllowed"] == true

        code = item["alpha2"].to_s.strip
        name = item["name"].to_s.strip
        next if code.blank? || name.blank?

        { code:, name: }
      end

      countries.sort_by! { |c| c[:name] }

      success(countries:)
    rescue JSON::ParserError => e
      Rails.logger.error("[Transak::FetchCountriesService] Invalid JSON: #{e.message}")
      failure(error: "Invalid JSON: #{e.message}")
    rescue Net::OpenTimeout, Net::ReadTimeout, SocketError, OpenSSL::SSL::SSLError, Errno::ECONNREFUSED => e
      Rails.logger.error("[Transak::FetchCountriesService] Network error: #{e.class} - #{e.message}")
      failure(error: "Network error: #{e.class} - #{e.message}")
    end

    private

    def base_url
      @base_url ||= ENV.fetch("TRANSAK_PARTNER_API_URL", "https://api.transak.com")
    end
  end
end
