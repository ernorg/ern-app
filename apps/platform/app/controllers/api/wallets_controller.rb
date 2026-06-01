# frozen_string_literal: true

class Api::WalletsController < Api::BaseController
  before_action :validate_address, only: :create
  before_action :verify_turnstile_token, only: :create

  def create
    new_wallet = !wallet.persisted?
    update_wallet(wallet)
    create_signup_referral(wallet)
    set_session_for_wallet(wallet)

    wallet_serializer = ::WalletSerializer.render_as_hash(wallet)
    wallet_serializer[:csrf_token] = form_authenticity_token # Since we reset the session, we need to set the CSRF token manually

    render json: wallet_serializer, status: new_wallet ? :created : :ok
  end

  def destroy
    clear_wallet_session
    render json: { success: true }, status: :ok
  end

  private

  def verify_turnstile_token
    # Skip Turnstile verification if turnstile is disabled
    return unless Config.get_bool("turnstile_enabled", default: false)

    # Skip Turnstile verification if preclearance cookie is present
    return if preclearance_cookie_present?

    # Skip Turnstile verification if wallet already exists
    return if wallet.persisted? # Skip Turnstile verification if wallet already exists

    turnstile_token = wallets_params[:turnstile_token]
    return render json: { error: "Turnstile token is required" }, status: :unprocessable_entity if turnstile_token.blank?

    verification_result = VerifyTurnstileToken.call(turnstile_token, request.remote_ip)
    return if verification_result.success?

    render json: { error: verification_result.error }, status: :forbidden
  end

  def create_signup_referral(wallet)
    referral_code = cookies[:referral_code]
    return unless referral_code.present?

    referred_by_wallet = Wallet.find_by(referral_code:)
    return unless referred_by_wallet.present?
    return if wallet.id == referred_by_wallet.id # Prevent self-referral

    # Prevent circular referrals (A -> B -> A)
    # Check up to 5 levels deep to ensure the new referrer wasn't referred by the current wallet
    current_check = referred_by_wallet
    5.times do
      break unless current_check

      referrer = current_check.referrals.first&.referred_by_wallet

      return if referrer&.id == wallet.id
      current_check = referrer
    end

    Referral.find_or_create_by(
      wallet:,
      referral_code:,
      referred_by_wallet:
    )
  end

  def validate_address
    address = wallets_params[:address]
    return render json: { error: "Address is required" }, status: :unprocessable_entity if address.blank?
    render json: { error: "Invalid Ethereum address format" }, status: :unprocessable_entity unless valid_ethereum_address?(address)
  end

  def wallet
    return @wallet if defined?(@wallet)

    address = wallets_params[:address]

    normalized_address = Wallet.normalize_address(address)
    @wallet = Wallet.find_by_address(normalized_address)
    @wallet ||= Wallet.new(address: normalized_address)
  end

  def preclearance_cookie_present?
    cookies[:cf_clearance].present?
  end

  def update_wallet(wallet)
    wallet.first_connected_at ||= Time.current
    wallet.last_connect_at = Time.current
    wallet.last_ip = request.remote_ip
    wallet.save!
  end

  def set_session_for_wallet(wallet)
    return if session[:wallet_id] == wallet.id && session[:wallet_address] == wallet.address

    session[:wallet_id] = wallet.id
    session[:wallet_address] = wallet.address
  end

  def clear_wallet_session
    session.delete(:wallet_id)
    session.delete(:wallet_address)
  end

  def wallets_params
    params.permit(:address, :turnstile_token)
  end
end
