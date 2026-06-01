# frozen_string_literal: true

class Api::BaseController < ApplicationController
  rescue_from ActionController::InvalidAuthenticityToken do
    render json: { error: "Invalid CSRF token", code: "invalid_csrf_token" }, status: :forbidden
  end

  private

  def require_wallet
    return if current_wallet.present?

    render json: { error: "Unauthorized" }, status: :unauthorized
  end

  def valid_ethereum_address?(address)
    return false if address.blank?

    Wallet.normalize_address(address).to_s.match?(Wallet::ETHEREUM_ADDRESS_REGEX)
  end
end
