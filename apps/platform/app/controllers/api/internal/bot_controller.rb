# frozen_string_literal: true

# Internal API consumed by ernesto-bot (Telegram bot).
# Authenticated via TOOLS_API_BOT_SECRET Bearer token — no user session.
#
# - telegram_claim:    Links a Telegram account to a platform user via a deep-link token.
# - telegram_by_email: Checks whether an email has a linked Telegram account.
# - authorization:     Returns whether a Telegram user is allowed to use the bot and their full context.
class Api::Internal::BotController < Api::BaseController
  skip_before_action :verify_authenticity_token
  before_action :verify_bot_secret!

  def telegram_claim
    result = TelegramClaimService.call(
      token: params.require(:token),
      telegram_user_id: params.require(:telegramUserId),
      telegram_username: params[:telegramUsername],
      telegram_first_name: params[:telegramFirstName]
    )

    if result.failed?
      case result.reason
      when "telegram_in_use"
        render json: { error: { code: "TELEGRAM_ALREADY_LINKED", message: "Telegram account is already linked to another user" } }, status: :conflict
      else
        render json: { error: { code: "INVALID_TOKEN", message: "Invalid or expired Telegram link token" } }, status: :bad_request
      end
    else
      render json: { data: { success: true, userId: result.user_id } }
    end
  end

  def telegram_by_email
    email = params[:email]&.strip&.downcase
    user = User.find_by(email:)

    unless user&.telegram_user_id.present?
      render json: { data: { linked: false } }
      return
    end

    render json: {
      data: {
        linked: true,
        telegramUserId: user.telegram_user_id,
        username: user.telegram_username,
        firstName: user.telegram_first_name,
        updatedAt: user.telegram_synced_at&.iso8601
      }
    }
  end

  def authorization
    telegram_user_id = params[:telegram_user_id]
    user = User.includes(:identities).find_by(telegram_user_id:)

    unless user
      render json: { data: { allowed: false } }
      return
    end

    linear_linked = user.identities.any? { _1.provider == "linear" }
    github_linked = user.identities.any? { _1.provider == "github" }

    render json: {
      data: {
        allowed: true,
        userId: user.id,
        context: {
          email: user.email,
          displayName: user.display_name || user.name,
          integrations: {
            telegram: true,
            linear: linear_linked,
            github: github_linked,
            email: true
          },
          profile: {
            linearId: user.linear_id,
            linearName: user.linear_name,
            githubLogin: user.github_login,
            walletAddress: user.wallet_address
          }
        }
      }
    }
  end

  private

  def verify_bot_secret!
    secret = ENV.fetch("TOOLS_API_BOT_SECRET", nil)
    token = request.headers["Authorization"]&.sub(/\ABearer\s+/i, "")

    if secret.blank?
      render json: { error: "Bot secret not configured" }, status: :internal_server_error
      return
    end

    unless token.present? && ActiveSupport::SecurityUtils.secure_compare(token, secret)
      render json: { error: "Unauthorized" }, status: :unauthorized
    end
  end
end
