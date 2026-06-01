# frozen_string_literal: true

# Test-only controller for setting session in system tests
# Only available in test environment
class TestSessionsController < ApplicationController
  skip_before_action :verify_authenticity_token

  def create
    raise "Only available in test environment" unless Rails.env.test?
    raise ArgumentError, "At least one of user_id or wallet_id is required" if params[:user_id].blank? && params[:wallet_id].blank?

    set_user_session if params[:user_id].present?
    set_wallet_session if params[:wallet_id].present?

    head :ok
  end

  private

  def set_user_session
    user = User.find(params[:user_id])

    # Match SessionsController OAuth login behavior.
    reset_session
    session[:user_id] = user.id
    session[:user_email] = user.email
  end

  def set_wallet_session
    wallet = Wallet.find(params[:wallet_id])

    # Match Api::WalletsController wallet connection behavior.
    session[:wallet_id] = wallet.id
    session[:wallet_address] = wallet.address
  end
end
