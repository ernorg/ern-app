# frozen_string_literal: true

require "json"
require "net/http"
require "uri"

module Transak
  class GenerateCheckoutUrlService < ServiceBase
    PAYMENT_METHOD_MAP = {
      "card" => "credit_debit_card",
      "sepa" => "sepa_bank_transfer",
      "bank_transfer" => "gbp_bank_transfer",
      "pix" => "pix"
    }.freeze

    NETWORK = "ethereum"

    def initialize(trade_type:, quote_currency_code:, base_currency_code:, base_currency_amount:, payment_method:, wallet_address:, locale: nil)
      @trade_type = trade_type
      @quote_currency_code = quote_currency_code
      @base_currency_code = base_currency_code
      @base_currency_amount = base_currency_amount.is_a?(BigDecimal) ? base_currency_amount.to_s("F") : base_currency_amount.to_s
      @payment_method = payment_method
      @wallet_address = wallet_address
      @locale = locale
    end

    def call
      return failure(error: "Provider is not configured") if api_key.blank? || referrer_domain.blank?
      return failure(error: "Unsupported payment method") unless PAYMENT_METHOD_MAP.key?(@payment_method)

      token_result = Transak::AccessTokenService.call
      return failure(error: "Failed to fetch access token") if token_result.failed?

      transak_payment_method = PAYMENT_METHOD_MAP.fetch(@payment_method)
      crypto_code = @trade_type == "sell" ? @base_currency_code : @quote_currency_code
      fiat_code = @trade_type == "sell" ? @quote_currency_code : @base_currency_code
      amount_param = @trade_type == "sell" ? { cryptoAmount: @base_currency_amount } : { fiatAmount: @base_currency_amount }

      widget_params = {
        apiKey: api_key,
        referrerDomain: referrer_domain,
        cryptoCurrencyCode: crypto_code.upcase,
        fiatCurrency: fiat_code.upcase,
        network: NETWORK,
        productsAvailed: @trade_type.upcase,
        paymentMethod: transak_payment_method,
        disableWalletAddressForm: true,
        hideExchangeScreen: true,
        themeColor: "#7d01ff"
      }.merge(amount_param)
      widget_params[:walletAddress] = @wallet_address if @wallet_address.present?
      if redirect_url.present?
        widget_params[:redirectURL] = redirect_url
        widget_params[:walletRedirection] = true if @trade_type == "sell"
      end

      uri = URI.parse("#{gateway_url}/api/v2/auth/session")
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 10) do |http|
        request = Net::HTTP::Post.new(uri)
        request["Content-Type"] = "application/json"
        request["Accept"] = "application/json"
        request["access-token"] = token_result.access_token
        request.body = { widgetParams: widget_params }.to_json
        http.request(request)
      end

      unless response.is_a?(Net::HTTPSuccess)
        msg = begin
          JSON.parse(response.body).dig("error", "message")
        rescue
          nil
        end
        return failure(error: "Transak widget URL API returned #{response.code}: #{msg || response.body}")
      end

      payload = JSON.parse(response.body)
      url = payload.dig("data", "widgetUrl").to_s.presence
      return failure(error: "Widget URL missing from response") unless url

      success(url:)
    rescue JSON::ParserError => e
      Rails.logger.error("[Transak::GenerateCheckoutUrlService] Invalid JSON: #{e.message}")
      failure(error: "Invalid JSON: #{e.message}")
    rescue Net::OpenTimeout, Net::ReadTimeout, SocketError, OpenSSL::SSL::SSLError, Errno::ECONNREFUSED => e
      Rails.logger.error("[Transak::GenerateCheckoutUrlService] Network error: #{e.class} - #{e.message}")
      failure(error: "Network error: #{e.class} - #{e.message}")
    end

    private

    def redirect_url
      app_url = ENV["APP_URL"].to_s.strip
      return nil if app_url.blank?

      locale_prefix = locale_path_prefix(@locale)
      "#{app_url}#{locale_prefix}/swaps?tab=buy_sell&trade=#{@trade_type}"
    end

    def locale_path_prefix(locale)
      normalized = locale.to_s.strip.downcase
      return "" if normalized.blank? || normalized == Locales::DEFAULT_LOCALE
      return "" unless Locales::NON_DEFAULT_LOCALE_CODES.include?(normalized)

      "/#{normalized}"
    end

    def api_key
      @api_key ||= ENV["TRANSAK_API_KEY"].to_s.strip
    end

    def referrer_domain
      @referrer_domain ||= ENV["TRANSAK_REFERRER_DOMAIN"].to_s.strip
    end

    def gateway_url
      @gateway_url ||= ENV.fetch("TRANSAK_GATEWAY_API_URL", "https://api-gateway.transak.com")
    end
  end
end
