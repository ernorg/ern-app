# frozen_string_literal: true

module Transak
  class FakeFetchQuoteService < ServiceBase
    PROVIDER_ID = "transak"

    CRYPTO_ASSETS = {
      "usdc" => { symbol: "USDC", name: "USD Coin", address: nil, decimals: 6 },
      "usdt" => { symbol: "USDT", name: "Tether USD", address: nil, decimals: 6 },
      "wbtc" => { symbol: "wBTC", name: "Wrapped Bitcoin", address: nil, decimals: 8 },
      "usdc_polygon" => { symbol: "USDC", name: "USD Coin", address: nil, decimals: 6 },
      "usdt_polygon" => { symbol: "USDT", name: "Tether USD", address: nil, decimals: 6 }
    }.freeze

    def initialize(trade_type:, quote_currency_code:, base_currency_code:, base_currency_amount:, payment_method:, wallet_address:, locale: nil)
      @trade_type = trade_type
      @quote_currency_code = quote_currency_code
      @base_currency_code = base_currency_code
      @base_currency_amount = BigDecimal(base_currency_amount.to_s)
      @payment_method = payment_method
      @wallet_address = wallet_address
    end

    def call
      crypto_code = @trade_type == "sell" ? @base_currency_code : @quote_currency_code
      crypto = CRYPTO_ASSETS[crypto_code.downcase]
      return failure(error: "Unsupported asset") unless crypto

      if @trade_type == "sell"
        amount_in = @base_currency_amount
        amount_out = (amount_in * BigDecimal("0.975")).round(2)
        amount_out_in_fiat = amount_out.to_f
        fiat_symbol = @quote_currency_code.upcase
      else
        amount_in = @base_currency_amount
        amount_out = (amount_in * BigDecimal("0.97")).round(2)
        amount_out_in_fiat = amount_in.to_f
        fiat_symbol = @base_currency_code.upcase
      end

      quote = {
        id: PROVIDER_ID,
        name: "Transak",
        logo_src: "/images/transak_logo.svg",
        href: "#transak-demo",
        amount_in: amount_in.to_f,
        amount_out: amount_out.to_f,
        amount_out_in_fiat:,
        crypto: {
          symbol: crypto[:symbol],
          name: crypto[:name],
          address: crypto[:address],
          decimals: crypto[:decimals]
        },
        fiat: {
          symbol: fiat_symbol,
          name: fiat_symbol
        },
        network_fee: 0.50,
        payment_method: @payment_method == "sepa" ? "sepa" : "card",
        provider_fee: (amount_in * BigDecimal("0.015")).round(2).to_f,
        receiver: {
          address: @wallet_address.presence
        }
      }

      success(quote:)
    end
  end
end
