# frozen_string_literal: true

# == Schema Information
#
# Table name: users
# Database name: primary
#
#  id                  :bigint           not null, primary key
#  alert_subscriptions :jsonb            not null
#  avatar_url          :string
#  display_name        :string
#  email               :string           not null
#  github_login        :string
#  last_ip             :string
#  last_sign_in_at     :datetime
#  linear_name         :string
#  name                :string
#  telegram_first_name :string
#  telegram_synced_at  :datetime
#  telegram_username   :string
#  wallet_address      :string
#  created_at          :datetime         not null
#  updated_at          :datetime         not null
#  linear_id           :string
#  telegram_user_id    :string
#
# Indexes
#
#  index_users_on_alert_subscriptions  (alert_subscriptions) USING gin
#  index_users_on_email                (email) UNIQUE
#  index_users_on_telegram_user_id     (telegram_user_id) UNIQUE
#
class User < ApplicationRecord
  include AlertSubscribable
  include Roleable

  has_many :identities, dependent: :destroy
  has_many :telegram_link_tokens, dependent: :destroy
  has_many :authored_notes, class_name: "Note", foreign_key: :author_user_id, dependent: :nullify,
                            inverse_of: :author_user

  validates :email, presence: true, uniqueness: { case_sensitive: false }

  before_validation :normalize_email

  private

  def normalize_email
    self.email = email&.downcase&.strip
  end
end
