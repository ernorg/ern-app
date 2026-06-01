# frozen_string_literal: true

require "openssl"
require "base64"
require "cgi"
require "uri"

module Moonpay
  class GenerateCheckoutUrlService < ServiceBase
    PAYMENT_METHOD_MAP = {
      "card" => "credit_debit_card",
      "sepa" => "sepa_bank_transfer",
      "bank_transfer" => "gbp_bank_transfer",
      "pix" => "pix_instant_payment"
    }.freeze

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

      url = if @trade_type == "sell"
        sell_widget_url(payment_method: moonpay_payment_method)
      else
        buy_widget_url(payment_method: moonpay_payment_method)
      end

      success(url:)
    end

    private

    def buy_widget_url(payment_method:)
      params = {
        apiKey: api_key,
        currencyCode: @quote_currency_code,
        defaultCurrencyCode: @quote_currency_code,
        baseCurrencyCode: @base_currency_code,
        baseCurrencyAmount: @base_currency_amount,
        paymentMethod: payment_method,
        colorCode: "#7d01ff"
      }
      params[:walletAddress] = @wallet_address if @wallet_address.present?
      params[:redirectURL] = redirect_url if redirect_url.present?
      signed_widget_url("https://buy.moonpay.com/v2/buy", params:)
    end

    def sell_widget_url(payment_method:)
      params = {
        apiKey: api_key,
        baseCurrencyCode: @base_currency_code,
        baseCurrencyAmount: @base_currency_amount,
        quoteCurrencyCode: @quote_currency_code,
        paymentMethod: payment_method,
        colorCode: "#7d01ff"
      }
      params[:refundWalletAddress] = @wallet_address if @wallet_address.present?
      params[:redirectURL] = redirect_url if redirect_url.present?
      signed_widget_url("https://sell.moonpay.com/", params:)
    end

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

    def signed_widget_url(base_url, params:)
      query = URI.encode_www_form(params)
      signature_payload = "?#{query}"
      digest = OpenSSL::HMAC.digest("sha256", secret_key, signature_payload)
      signature = CGI.escape(Base64.strict_encode64(digest))
      "#{base_url}?#{query}&signature=#{signature}"
    end

    def api_key
      @api_key ||= ENV["MOONPAY_PUBLISHABLE_API_KEY"].to_s.strip
    end

    def secret_key
      @secret_key ||= ENV["MOONPAY_SECRET_KEY"].to_s.strip
    end
  end
end
