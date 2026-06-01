# frozen_string_literal: true

require "json"
require "net/http"
require "uri"

module Transak
  class FetchQuoteService < ServiceBase
    PAYMENT_METHOD_MAP = {
      "card" => "credit_debit_card",
      "sepa" => "sepa_bank_transfer",
      "bank_transfer" => "gbp_bank_transfer",
      "pix" => "pix"
    }.freeze

    PROVIDER_ID = "transak"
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

      transak_payment_method = PAYMENT_METHOD_MAP.fetch(@payment_method)

      quote_response = fetch_quote(transak_payment_method:)
      unless quote_response.is_a?(Net::HTTPSuccess)
        msg = begin
          JSON.parse(quote_response.body).dig("error", "message")
        rescue
          nil
        end
        return failure(error: "Transak quote API returned #{quote_response.code}: #{msg || quote_response.body}")
      end

      quote_payload = JSON.parse(quote_response.body)
      quote_data = quote_payload["response"]

      quote = normalize_quote(quote_data:)
      success(quote:)
    rescue JSON::ParserError => e
      Rails.logger.error("[Transak::FetchQuoteService] Invalid JSON: #{e.message}")
      failure(error: "Invalid JSON: #{e.message}")
    rescue Net::OpenTimeout, Net::ReadTimeout, SocketError, OpenSSL::SSL::SSLError, Errno::ECONNREFUSED => e
      Rails.logger.error("[Transak::FetchQuoteService] Network error: #{e.class} - #{e.message}")
      failure(error: "Network error: #{e.class} - #{e.message}")
    end

    private

    def fetch_quote(transak_payment_method:)
      crypto_code = @trade_type == "sell" ? @base_currency_code : @quote_currency_code
      fiat_code = @trade_type == "sell" ? @quote_currency_code : @base_currency_code

      uri = URI.parse("#{partner_api_url}/api/v1/pricing/public/quotes")
      amount_param = @trade_type == "sell" ? { cryptoAmount: @base_currency_amount } : { fiatAmount: @base_currency_amount }

      uri.query = URI.encode_www_form(
        {
          partnerApiKey: api_key,
          fiatCurrency: fiat_code.upcase,
          cryptoCurrency: crypto_code.upcase,
          isBuyOrSell: @trade_type.upcase,
          network: NETWORK,
          paymentMethod: transak_payment_method
        }.merge(amount_param)
      )

      Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 10) do |http|
        request = Net::HTTP::Get.new(uri)
        request["Accept"] = "application/json"
        http.request(request)
      end
    end

    def normalize_quote(quote_data:)
      crypto_code = quote_data["cryptoCurrency"].to_s
      fiat_code = quote_data["fiatCurrency"].to_s
      normalized_crypto = crypto_code.downcase
      crypto_contract = resolve_crypto_contract(normalized_crypto)

      fee_breakdown = Array(quote_data["feeBreakdown"])
      transak_fee = fee_breakdown.find { |f| f["id"] == "transak_fee" }&.fetch("value", 0).to_f
      network_fee = fee_breakdown.find { |f| f["id"] == "network_fee" }&.fetch("value", 0).to_f

      fiat_amount = quote_data["fiatAmount"].to_f
      crypto_amount = quote_data["cryptoAmount"].to_f

      if @trade_type == "sell"
        amount_in = crypto_amount
        amount_out = fiat_amount
        amount_out_in_fiat = fiat_amount
      else
        amount_in = fiat_amount
        amount_out = crypto_amount
        amount_out_in_fiat = fiat_amount
      end

      {
        id: PROVIDER_ID,
        name: "Transak",
        logo_src: "/images/transak.png",
        href: nil,
        amount_in:,
        amount_out:,
        amount_out_in_fiat:,
        crypto: {
          symbol: crypto_code.upcase,
          name: crypto_contract&.underlying_asset || crypto_code.upcase,
          address: resolve_underlying_address(crypto_contract),
          decimals: crypto_contract&.decimals
        },
        fiat: {
          symbol: fiat_code.upcase,
          name: fiat_code.upcase
        },
        network_fee: network_fee.round(2),
        payment_method: payment_method_label(quote_data["paymentMethod"].to_s.presence || @payment_method),
        provider_fee: transak_fee.round(2),
        receiver: {
          address: @wallet_address.presence
        }
      }
    end

    def payment_method_label(value)
      return "card" if value.blank?
      return "card" if value.include?("card")
      return "sepa" if value.include?("sepa")
      return "bank_transfer" if value.include?("gbp")
      return "pix" if value.include?("pix")

      value
    end

    def resolve_crypto_contract(symbol)
      Contract.for_asset(symbol)
    rescue RuntimeError => e
      Rails.logger.error("[Transak::FetchQuoteService] Failed to resolve contract for #{symbol}: #{e.message}")
      nil
    end

    def resolve_underlying_address(contract)
      contract&.underlying_address
    rescue RuntimeError => e
      Rails.logger.error("[Transak::FetchQuoteService] Failed to resolve underlying address: #{e.message}")
      nil
    end

    def api_key
      @api_key ||= ENV["TRANSAK_API_KEY"].to_s.strip
    end

    def referrer_domain
      @referrer_domain ||= ENV["TRANSAK_REFERRER_DOMAIN"].to_s.strip
    end

    def partner_api_url
      @partner_api_url ||= ENV.fetch("TRANSAK_PARTNER_API_URL", "https://api.transak.com")
    end
  end
end
