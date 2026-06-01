# frozen_string_literal: true

class Admin::IntegrationsController < Admin::BaseController
  def create_telegram_link
    result = TelegramLinkService.call(user: current_user, ip: request.remote_ip)

    render json: {
      data: {
        token: result.token,
        deepLinkUrl: result.deep_link_url,
        expiresAt: result.expires_at.iso8601
      }
    }, status: :created
  end

  def destroy_telegram
    ApplicationRecord.transaction do
      current_user.telegram_link_tokens.where(consumed_at: nil).delete_all
      current_user.update!(
        telegram_user_id: nil,
        telegram_username: nil,
        telegram_first_name: nil,
        telegram_synced_at: nil
      )
    end

    render json: { data: { success: true } }
  end

  def destroy_linear
    current_user.identities.where(provider: "linear").destroy_all
    current_user.update!(linear_id: nil, linear_name: nil)

    render json: { data: { success: true } }
  end

  def update_profile
    wallet = params[:walletAddress]&.strip.presence

    if wallet && !/\A0x[a-fA-F0-9]{40}\z/.match?(wallet)
      render json: { error: { code: "VALIDATION_ERROR", message: "Invalid Ethereum address" } }, status: :bad_request
      return
    end

    current_user.update!(wallet_address: wallet) if params.key?(:walletAddress)

    render json: { data: profile_json(current_user) }
  end

  private

  def profile_json(user)
    {
      userId: user.id,
      displayName: user.display_name || user.name,
      linearId: user.linear_id,
      linearName: user.linear_name,
      githubLogin: user.github_login,
      walletAddress: user.wallet_address
    }
  end
end
