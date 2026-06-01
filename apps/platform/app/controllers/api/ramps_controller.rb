# frozen_string_literal: true

require "bigdecimal"

class Api::RampsController < Api::BaseController
  before_action :require_swaps_enabled
  before_action :require_trade_type_enabled, only: %i[quotes checkout]
  before_action :require_wallet

  ALLOWED_TRADE_TYPES = %w[buy sell].freeze
  ALLOWED_QUOTE_CURRENCIES = %w[usdc usdt wbtc].freeze
  ALLOWED_PAYMENT_METHODS = %w[card sepa bank_transfer pix].freeze
  ALLOWED_PROVIDERS = %w[moonpay transak].freeze

  BLOCKED_COUNTRIES = %w[
    BI CF CU KP CD GN GW HT IR LY ML MM NI NE SO SD YE ZW
    US BY RU AS GU MP PR UM VI SY VE GB
  ].to_set.freeze

  # POST /api/ramps/quotes
  # Returns quotes from ALL providers.
  def quotes
    trade_type = params[:tradeType].to_s.downcase
    quote_currency_code = params[:quoteCurrencyCode].to_s.downcase
    base_currency_code = params[:baseCurrencyCode].to_s.downcase
    payment_method = params[:paymentMethod].to_s.downcase
    begin
      base_currency_amount = BigDecimal(params[:baseCurrencyAmount].to_s)
    rescue ArgumentError, TypeError
      return render_invalid("Invalid amount")
    end
    wallet_address = current_wallet.address

    return render_invalid("Invalid trade type") unless ALLOWED_TRADE_TYPES.include?(trade_type)
    return render_invalid("Invalid payment method") unless ALLOWED_PAYMENT_METHODS.include?(payment_method)
    return render_invalid("Invalid amount") if base_currency_amount <= 0

    crypto_code = trade_type == "sell" ? base_currency_code : quote_currency_code
    return render_invalid("Invalid crypto currency") unless ALLOWED_QUOTE_CURRENCIES.include?(crypto_code)
    return render_invalid("Invalid fiat currency") if (trade_type == "sell" ? quote_currency_code : base_currency_code).blank?

    locale = params[:locale].to_s.strip.presence

    result = Quotes::FetchQuotesService.call(
      trade_type:,
      quote_currency_code:,
      base_currency_code:,
      base_currency_amount:,
      payment_method:,
      wallet_address:,
      locale:
    )

    if result.failed?
      Rails.logger.info("[Api::RampsController#quotes] No quotes available: #{result.error}")
      return render json: { providers: [] }
    end

    render json: { providers: result.providers }
  end

  # POST /api/ramps/checkout
  # Generates a checkout URL for a single provider (lazy, on user click).
  def checkout
    trade_type = params[:tradeType].to_s.downcase
    quote_currency_code = params[:quoteCurrencyCode].to_s.downcase
    base_currency_code = params[:baseCurrencyCode].to_s.downcase
    payment_method = params[:paymentMethod].to_s.downcase
    begin
      base_currency_amount = BigDecimal(params[:baseCurrencyAmount].to_s)
    rescue ArgumentError, TypeError
      return render_invalid("Invalid amount")
    end
    wallet_address = current_wallet.address

    return render_invalid("Invalid trade type") unless ALLOWED_TRADE_TYPES.include?(trade_type)
    return render_invalid("Invalid payment method") unless ALLOWED_PAYMENT_METHODS.include?(payment_method)
    return render_invalid("Invalid amount") if base_currency_amount <= 0

    crypto_code = trade_type == "sell" ? base_currency_code : quote_currency_code
    return render_invalid("Invalid crypto currency") unless ALLOWED_QUOTE_CURRENCIES.include?(crypto_code)
    return render_invalid("Invalid fiat currency") if (trade_type == "sell" ? quote_currency_code : base_currency_code).blank?

    locale = params[:locale].to_s.strip.presence

    checkout_params = {
      trade_type:,
      quote_currency_code:,
      base_currency_code:,
      base_currency_amount:,
      payment_method:,
      wallet_address:,
      locale:
    }

    case resolve_provider
    when "moonpay"
      result = Moonpay::GenerateCheckoutUrlService.call(**checkout_params)
    when "transak"
      result = Transak::GenerateCheckoutUrlService.call(**checkout_params)
    else
      return render_invalid("Unknown provider")
    end

    if result.failed?
      return render json: { error: result.error }, status: :bad_gateway
    end

    render json: { url: result.url }
  end

  # POST /api/ramps/limits
  # Returns limits for a single provider.
  def limits
    trade_type = params[:tradeType].to_s.downcase.presence || "buy"
    currency_code = params[:currencyCode].to_s.downcase
    base_currency_code = params[:baseCurrencyCode].to_s.downcase
    payment_method = params[:paymentMethod].to_s.downcase

    return render_invalid("Invalid currency") unless ALLOWED_QUOTE_CURRENCIES.include?(currency_code)
    return render_invalid("Invalid payment method") unless ALLOWED_PAYMENT_METHODS.include?(payment_method)
    return render_invalid("Invalid base currency") if base_currency_code.blank?

    case resolve_provider
    when "moonpay"
      result = Moonpay::FetchLimitsService.call(currency_code:, base_currency_code:, payment_method:)
    when "transak"
      result = Transak::FetchLimitsService.call(currency_code:, base_currency_code:, payment_method:)
    else
      return render_invalid("Unknown provider")
    end

    if result.failed?
      return render json: { error: result.error }, status: :bad_gateway
    end

    if trade_type == "sell"
      render json: { min_amount: result.min_sell_amount, max_amount: result.max_sell_amount }
    else
      render json: { min_amount: result.min_buy_amount, max_amount: result.max_buy_amount }
    end
  end

  # POST /api/ramps/badges
  # Returns KYC badge status for a single provider.
  def badges
    wallet_address = current_wallet.address

    case resolve_provider
    when "moonpay"
      result = Moonpay::FetchBadgesService.call(wallet_address:)
      render json: { id_verified: result.success? && result.id_verified }
    when "transak"
      render json: { id_verified: false }
    else
      render_invalid("Unknown provider")
    end
  end

  # POST /api/ramps/verify_transaction
  # Verifies a sell transaction with the provider and returns authoritative deposit details.
  UUID_FORMAT = /\A[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\z/i

  def verify_transaction
    transaction_id = params[:transactionId].to_s.strip

    return render_invalid("Transaction ID is required") if transaction_id.blank?
    return render_invalid("Invalid transaction ID format") unless UUID_FORMAT.match?(transaction_id)

    case resolve_provider
    when "moonpay"
      result = Moonpay::VerifyTransactionService.call(transaction_id:)
    when "transak"
      result = Transak::VerifyTransactionService.call(transaction_id:)
    else
      return render_invalid("Unknown provider")
    end

    if result.failed?
      return render json: { error: result.error }, status: :unprocessable_entity
    end

    render json: {
      transactionId: result.transaction_id,
      status: result.status,
      baseCurrencyCode: result.base_currency_code,
      baseCurrencyAmount: result.base_currency_amount,
      depositWalletAddress: result.deposit_wallet_address,
      depositWalletAddressTag: result.deposit_wallet_address_tag
    }
  end

  # POST /api/ramps/countries
  # Returns supported countries for a single provider.
  def countries
    case resolve_provider
    when "moonpay"
      result = Moonpay::FetchCountriesService.call
    when "transak"
      result = Transak::FetchCountriesService.call
    else
      return render_invalid("Unknown provider")
    end

    if result.failed?
      return render json: { error: result.error }, status: :bad_gateway
    end

    countries = result.countries.reject { |c| BLOCKED_COUNTRIES.include?(c[:code]) }
    render json: { countries: }
  end

  # POST /api/ramps/payment_methods
  # Returns available payment methods for a single provider.
  def payment_methods
    country_code = params[:countryCode].to_s.strip
    currency_code = params[:currencyCode].to_s.strip

    return render_invalid("Country code is required") if country_code.blank?
    return render_invalid("Currency code is required") if currency_code.blank?

    case resolve_provider
    when "moonpay"
      result = Moonpay::FetchPaymentMethodsService.call(country_code:, currency_code:)
    when "transak"
      result = Transak::FetchPaymentMethodsService.call(country_code:, currency_code:)
    else
      return render_invalid("Unknown provider")
    end

    if result.failed?
      return render json: { error: result.error }, status: :bad_gateway
    end

    render json: { payment_methods: result.payment_methods }
  end

  private

  def resolve_provider
    provider = params[:provider].to_s.downcase
    return provider if ALLOWED_PROVIDERS.include?(provider)

    nil
  end

  def render_invalid(message)
    render json: { error: message }, status: :unprocessable_entity
  end

  def require_swaps_enabled
    head :not_found unless Config.get_bool("ramp_swaps_enabled", default: false)
  end

  def require_trade_type_enabled
    trade_type = params[:tradeType].to_s.downcase
    case trade_type
    when "buy"
      head :not_found unless Config.get_bool("ramp_buy_enabled", default: true)
    when "sell"
      head :not_found unless Config.get_bool("ramp_sell_enabled", default: true)
    end
  end
end
