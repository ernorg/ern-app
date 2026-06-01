# frozen_string_literal: true

require "json"
require "net/http"
require "uri"

module Transak
  class AccessTokenService < ServiceBase
    CACHE_KEY = "transak_access_token"
    CACHE_TTL = 6.days
    REFRESH_TOKEN_PATH = "/partners/api/v2/refresh-token"

    def call
      return failure(error: "Provider is not configured") if api_key.blank? || api_secret.blank?

      cached = Rails.cache.read(CACHE_KEY)
      return success(access_token: cached) if cached.present?

      uri = URI.parse("#{base_url}#{REFRESH_TOKEN_PATH}")

      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 10) do |http|
        request = Net::HTTP::Post.new(uri)
        request["Content-Type"] = "application/json"
        request["Accept"] = "application/json"
        request["api-secret"] = api_secret
        request.body = { apiKey: api_key }.to_json
        http.request(request)
      end

      unless response.is_a?(Net::HTTPSuccess)
        return failure(error: "Transak refresh token API returned #{response.code}")
      end

      payload = JSON.parse(response.body)
      token = payload.dig("data", "accessToken").to_s.presence

      unless token
        return failure(error: "Access token missing from response")
      end

      Rails.cache.write(CACHE_KEY, token, expires_in: CACHE_TTL)
      success(access_token: token)
    rescue JSON::ParserError => e
      Rails.logger.error("[Transak::AccessTokenService] Invalid JSON: #{e.message}")
      failure(error: "Invalid JSON: #{e.message}")
    rescue Net::OpenTimeout, Net::ReadTimeout, SocketError, OpenSSL::SSL::SSLError, Errno::ECONNREFUSED => e
      Rails.logger.error("[Transak::AccessTokenService] Network error: #{e.class} - #{e.message}")
      failure(error: "Network error: #{e.class} - #{e.message}")
    end

    private

    def api_key
      @api_key ||= ENV["TRANSAK_API_KEY"].to_s.strip
    end

    def api_secret
      @api_secret ||= ENV["TRANSAK_API_SECRET"].to_s.strip
    end

    def base_url
      @base_url ||= ENV.fetch("TRANSAK_PARTNER_API_URL", "https://api.transak.com")
    end
  end
end
