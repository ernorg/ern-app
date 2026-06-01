# frozen_string_literal: true

class TelegramLinkService < ServiceBase
  LINK_TOKEN_TTL = 10.minutes

  def initialize(user:, ip: nil)
    @user = user
    @ip = ip
  end

  def call
    TelegramLinkToken.where("expires_at < ?", Time.current).delete_all

    token = SecureRandom.hex(24)
    expires_at = LINK_TOKEN_TTL.from_now

    @user.with_lock do
      @user.telegram_link_tokens.where(consumed_at: nil).delete_all

      TelegramLinkToken.create!(
        token:,
        user: @user,
        expires_at:,
        created_ip: @ip
      )
    end

    bot_username = ENV.fetch("TELEGRAM_BOT_USERNAME")
    deep_link_url = "https://t.me/#{bot_username}?start=link_#{token}"

    success(token:, deep_link_url:, expires_at:)
  end
end
