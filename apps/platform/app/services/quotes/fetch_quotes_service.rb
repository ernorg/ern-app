# frozen_string_literal: true

module Quotes
  class FetchQuotesService < ServiceBase
    PROVIDER_CLASSES = [
      Moonpay::FetchQuoteService,
      Transak::FetchQuoteService
    ].freeze

    def initialize(trade_type:, quote_currency_code:, base_currency_code:, base_currency_amount:, payment_method:, wallet_address:, locale: nil)
      @trade_type = trade_type
      @quote_currency_code = quote_currency_code
      @base_currency_code = base_currency_code
      @base_currency_amount = base_currency_amount
      @payment_method = payment_method
      @wallet_address = wallet_address
      @locale = locale
    end

    def call
      quote_params = {
        trade_type: @trade_type,
        quote_currency_code: @quote_currency_code,
        base_currency_code: @base_currency_code,
        base_currency_amount: @base_currency_amount,
        payment_method: @payment_method,
        wallet_address: @wallet_address,
        locale: @locale
      }

      providers = []
      errors = []

      PROVIDER_CLASSES.each do |provider_class|
        result = provider_class.call(**quote_params)
        if result.success?
          providers << result.quote
        else
          errors << "#{provider_class.name}: #{result.error}"
        end
      rescue StandardError => e
        Rails.logger.error("[Quotes::FetchQuotesService] #{provider_class.name} failed: #{e.message}")
        errors << "#{provider_class.name}: #{e.message}"
      end

      return failure(error: errors.join("; ")) if providers.empty? && errors.any?
      return failure(error: "No quote providers available") if providers.empty?

      success(providers:)
    end
  end
end
