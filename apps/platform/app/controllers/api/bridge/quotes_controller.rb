# frozen_string_literal: true

class Api::Bridge::QuotesController < Api::BaseController
  before_action :require_swaps_enabled
  before_action :require_bridge_enabled
  before_action :require_wallet

  PROVIDERS = [Bridge::SymbiosisSwap].freeze
  MAX_SLIPPAGE_BPS = 10_000

  def create
    permitted = quote_params
    token_in = permitted[:tokenAmountIn]
    token_out = permitted[:tokenOut]

    errors = []

    unless token_in.is_a?(ActionController::Parameters) || token_in.is_a?(Hash)
      errors << "tokenAmountIn must be an object"
    end

    unless token_out.is_a?(ActionController::Parameters) || token_out.is_a?(Hash)
      errors << "tokenOut must be an object"
    end

    if errors.any?
      return render json: { errors: }, status: :unprocessable_entity
    end

    errors << "tokenAmountIn.address is required" if token_in[:address].blank?
    errors << "tokenAmountIn.chainId is required" if token_in[:chainId].blank?
    errors << "tokenOut.address is required" if token_out[:address].blank?
    errors << "tokenOut.chainId is required" if token_out[:chainId].blank?
    errors << "from must be a valid address" unless permitted[:from].to_s.match?(/\A0x[0-9a-fA-F]{40}\z/)
    errors << "to is required" if permitted[:to].blank?

    amount = Integer(token_in[:amount], 10) rescue nil
    errors << "tokenAmountIn.amount must be a positive integer" unless amount&.positive?

    if permitted[:slippage].present?
      slippage = Integer(permitted[:slippage].to_s, 10) rescue nil
      if slippage.nil? || !slippage.between?(1, MAX_SLIPPAGE_BPS)
        errors << "slippage must be an integer between 1 and #{MAX_SLIPPAGE_BPS}"
      end
    end

    if errors.any?
      return render json: { errors: }, status: :unprocessable_entity
    end

    payload = permitted.to_h.deep_symbolize_keys
    payload[:tokenAmountIn][:chainId] = payload[:tokenAmountIn][:chainId].to_i
    payload[:tokenAmountIn][:decimals] = payload[:tokenAmountIn][:decimals].to_i if payload[:tokenAmountIn][:decimals].present?
    payload[:tokenOut][:chainId] = payload[:tokenOut][:chainId].to_i
    payload[:tokenOut][:decimals] = payload[:tokenOut][:decimals].to_i if payload[:tokenOut][:decimals].present?
    payload[:slippage] = payload[:slippage].to_i if payload[:slippage].present?

    results = PROVIDERS.map do |provider|
      provider.call(payload)
    rescue StandardError => e
      Rails.logger.error "[Bridge::QuotesController] #{provider.name} raised: #{e.class} – #{e.message}"
      OpenStruct.new(provider: provider::PROVIDER_NAME, status: 500, body: { "error" => "Internal error" })
    end

    quotes = results.map do |result|
      body = result.body.is_a?(Hash) ? result.body : { "data" => result.body }
      { provider: result.provider, status: result.status, **body }
    end

    render json: { quotes: }
  rescue ActionController::ParameterMissing => e
    render json: { errors: [e.message] }, status: :unprocessable_entity
  end

  private

  def quote_params
    params.require(:tokenAmountIn)
    params.require(:tokenOut)
    params.require(:from)
    params.require(:to)

    params.permit(
      :from, :to, :slippage,
      tokenAmountIn: [:address, :amount, :chainId, :decimals],
      tokenOut: [:address, :chainId, :symbol, :decimals]
    )
  end

  def require_swaps_enabled
    head :not_found unless Config.get_bool("ramp_swaps_enabled", default: false)
  end

  def require_bridge_enabled
    head :not_found unless Config.get_bool("bridge_enabled", default: true)
  end
end
