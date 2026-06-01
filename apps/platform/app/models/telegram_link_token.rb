# frozen_string_literal: true

# == Schema Information
#
# Table name: telegram_link_tokens
# Database name: primary
#
#  consumed_at :datetime
#  created_ip  :string
#  expires_at  :datetime         not null
#  token       :string           not null, primary key
#  created_at  :datetime         not null
#  user_id     :bigint           not null
#
# Indexes
#
#  index_telegram_link_tokens_on_user_id  (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (user_id => users.id)
#
class TelegramLinkToken < ApplicationRecord
  self.primary_key = :token

  belongs_to :user

  validates :token, presence: true, uniqueness: true
  validates :expires_at, presence: true

  scope :valid, -> { where(consumed_at: nil).where("expires_at > ?", Time.current) }

  def expired?
    expires_at <= Time.current
  end

  def consumed?
    consumed_at.present?
  end

  def claimable?
    !expired? && !consumed?
  end
end
