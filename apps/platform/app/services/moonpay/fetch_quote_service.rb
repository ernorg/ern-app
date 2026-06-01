# frozen_string_literal: true

require "json"
require "net/http"
require "uri"

module Moonpay
  class FetchQuoteService < ServiceBase
    PAYMENT_METHOD_MAP = {
      "card" => "credit_debit_card",
      "sepa" => "sepa_bank_transfer",
      "bank_transfer" => "gbp_bank_transfer",
      "pix" => "pix_instant_payment"
    }.freeze

    PROVIDER_ID = "moonpay"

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
      return failure(error: "Provider is not configured") if api_key.blank? || secret_key.blank?
      return failure(error: "Unsupported trade type") unless %w[buy sell].include?(@trade_type)
      return failure(error: "Unsupported payment method") unless PAYMENT_METHOD_MAP.key?(@payment_method)

      moonpay_payment_method = PAYMENT_METHOD_MAP.fetch(@payment_method)
      response = request_quote(moonpay_payment_method:)

      unless response.is_a?(Net::HTTPSuccess)
        return failure(error: "API returned #{response.code}")
      end

      payload = JSON.parse(response.body)
      quote = normalize_quote(payload:, moonpay_payment_method:)
      success(quote:)
    rescue JSON::ParserError => e
      Rails.logger.error("[Moonpay::FetchQuoteService] Invalid JSON: #{e.message}")
      failure(error: "Invalid JSON: #{e.message}")
    rescue Net::OpenTimeout, Net::ReadTimeout, SocketError, OpenSSL::SSL::SSLError, Errno::ECONNREFUSED => e
      Rails.logger.error("[Moonpay::FetchQuoteService] Network error: #{e.class} - #{e.message}")
      failure(error: "Network error: #{e.class} - #{e.message}")
    end

    private

    def api_key
      @api_key ||= ENV["MOONPAY_PUBLISHABLE_API_KEY"].to_s.strip
    end

    def secret_key
      @secret_key ||= ENV["MOONPAY_SECRET_KEY"].to_s.strip
    end

    def request_quote(moonpay_payment_method:)
      if @trade_type == "sell"
        uri = URI.parse("https://api.moonpay.com/v3/currencies/#{@base_currency_code}/sell_quote")
        uri.query = URI.encode_www_form(
          apiKey: api_key,
          baseCurrencyAmount: @base_currency_amount,
          quoteCurrencyCode: @quote_currency_code,
          paymentMethod: moonpay_payment_method
        )
      else
        uri = URI.parse("https://api.moonpay.com/v3/currencies/#{@quote_currency_code}/buy_quote")
        uri.query = URI.encode_www_form(
          apiKey: api_key,
          baseCurrencyAmount: @base_currency_amount,
          baseCurrencyCode: @base_currency_code,
          paymentMethod: moonpay_payment_method
        )
      end

      request = Net::HTTP::Get.new(uri)
      request["Accept"] = "application/json"

      Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 10) do |http|
        http.request(request)
      end
    end

    def normalize_quote(payload:, moonpay_payment_method:)
      base_currency_info = payload["baseCurrency"].is_a?(Hash) ? payload["baseCurrency"] : {}
      quote_currency_info = payload["quoteCurrency"].is_a?(Hash) ? payload["quoteCurrency"] : {}
      amount_in = BigDecimal(payload["baseCurrencyAmount"].to_s)
      amount_out = BigDecimal(payload["quoteCurrencyAmount"].to_s)

      if @trade_type == "sell"
        crypto_symbol = base_currency_info["code"].to_s.presence || @base_currency_code
        fiat_symbol = quote_currency_info["code"].to_s.presence || payload["quoteCurrencyCode"].to_s.presence || "usd"
      else
        crypto_symbol = quote_currency_info["code"].to_s.presence || payload["quoteCurrencyCode"].to_s.presence || @quote_currency_code
        fiat_symbol = base_currency_info["code"].to_s.presence || @base_currency_code
      end

      normalized_crypto_symbol = crypto_symbol.downcase
      crypto_contract = resolve_crypto_contract(normalized_crypto_symbol)
      normalized_fiat_symbol = fiat_symbol.upcase

      if @trade_type == "sell"
        amount_out_in_fiat = amount_out.round(2).to_f
        crypto_name = base_currency_info["name"].to_s.presence || crypto_contract&.underlying_asset || crypto_symbol.upcase
        fiat_name = quote_currency_info["name"].to_s.presence || normalized_fiat_symbol
      else
        fiat_rate = BigDecimal(payload["quoteCurrencyPrice"].to_s)
        fiat_rate = BigDecimal(payload["baseCurrencyPrice"].to_s) if fiat_rate.zero?
        if fiat_rate.zero?
          Rails.logger.warn("[Moonpay::FetchQuoteService] Missing fiat rate — quoteCurrencyPrice and baseCurrencyPrice both absent or zero, skipping fiat conversion")
        end
        amount_out_in_fiat = fiat_rate.zero? ? amount_in.to_f : (amount_out * fiat_rate).round(2).to_f
        crypto_name = quote_currency_info["name"].to_s.presence || crypto_contract&.underlying_asset || crypto_symbol.upcase
        fiat_name = base_currency_info["name"].to_s.presence || normalized_fiat_symbol
      end

      {
        id: PROVIDER_ID,
        name: "MoonPay",
        logo_src: "/images/moonpay_black.png",
        href: nil,
        amount_in: amount_in.to_f,
        amount_out: amount_out.to_f,
        amount_out_in_fiat:,
        crypto: {
          symbol: crypto_symbol.upcase,
          name: crypto_name,
          address: resolve_underlying_address(crypto_contract),
          decimals: crypto_contract&.decimals
        },
        fiat: {
          symbol: normalized_fiat_symbol,
          name: fiat_name
        },
        network_fee: payload["networkFeeAmount"].to_f.round(2),
        payment_method: payment_method_label(payload["paymentMethod"].to_s.presence || payload["paymentMethodType"].to_s.presence || @payment_method),
        provider_fee: payload["feeAmount"].to_f.round(2),
        receiver: {
          address: @wallet_address.presence
        }
      }
    end

    def payment_method_label(value)
      return "card" if value.blank?
      return "card" if value.include?("card")
      return "sepa" if value.include?("sepa")

      value
    end

    def resolve_crypto_contract(symbol)
      Contract.for_asset(symbol)
    rescue RuntimeError => e
      Rails.logger.error("[Moonpay::FetchQuoteService] Failed to resolve contract for #{symbol}: #{e.message}")
      nil
    end

    def resolve_underlying_address(contract)
      contract&.underlying_address
    rescue RuntimeError => e
      Rails.logger.error("[Moonpay::FetchQuoteService] Failed to resolve underlying address: #{e.message}")
      nil
    end
  end
end
