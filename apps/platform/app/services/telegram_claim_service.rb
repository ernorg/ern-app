# frozen_string_literal: true

class TelegramClaimService < ServiceBase
  def initialize(token:, telegram_user_id:, telegram_username: nil, telegram_first_name: nil)
    @token = token
    @telegram_user_id = telegram_user_id
    @telegram_username = telegram_username
    @telegram_first_name = telegram_first_name
  end

  def call
    TelegramLinkToken.where("expires_at < ?", Time.current).delete_all

    ApplicationRecord.transaction do
      link_token = TelegramLinkToken.lock.find_by(token: @token)

      unless link_token&.claimable?
        return failure(reason: "invalid_token")
      end

      existing = User.where(telegram_user_id: @telegram_user_id).where.not(id: link_token.user_id).first
      if existing
        return failure(reason: "telegram_in_use")
      end

      link_token.update!(consumed_at: Time.current)

      user = link_token.user
      begin
        user.update!(
          telegram_user_id: @telegram_user_id,
          telegram_username: @telegram_username,
          telegram_first_name: @telegram_first_name,
          telegram_synced_at: Time.current
        )
      rescue ActiveRecord::RecordNotUnique
        return failure(reason: "telegram_in_use")
      end

      success(user_id: user.id)
    end
  end
end
