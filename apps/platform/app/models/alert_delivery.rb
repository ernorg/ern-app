# frozen_string_literal: true

# == Schema Information
#
# Table name: alert_deliveries
# Database name: primary
#
#  id                :bigint           not null, primary key
#  alert_type        :integer          not null
#  channel           :integer          default("telegram")
#  delivered_at      :datetime
#  error_message     :text
#  status            :integer          default("pending"), not null
#  created_at        :datetime         not null
#  updated_at        :datetime         not null
#  contract_event_id :bigint           not null
#  telegram_chat_id  :string
#  user_id           :bigint
#
# Indexes
#
#  index_alert_deliveries_on_contract_event_id   (contract_event_id)
#  index_alert_deliveries_on_created_at          (created_at)
#  index_alert_deliveries_on_status              (status)
#  index_alert_deliveries_on_tg_chat_event_type  (telegram_chat_id,contract_event_id,alert_type) UNIQUE WHERE (telegram_chat_id IS NOT NULL)
#  index_alert_deliveries_on_user_event_type     (user_id,contract_event_id,alert_type) UNIQUE WHERE (user_id IS NOT NULL)
#  index_alert_deliveries_on_user_id             (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (contract_event_id => contract_events.id)
#  fk_rails_...  (user_id => users.id)
#
class AlertDelivery < ApplicationRecord
  CHANNEL_TELEGRAM = :telegram

  STATUS_PENDING = :pending
  STATUS_DELIVERED = :delivered
  STATUS_ERROR = :error

  ALERT_TYPE_CONTRACT_DEPOSIT = :contract_deposit
  ALERT_TYPE_CONTRACT_WITHDRAW = :contract_withdraw

  belongs_to :user, optional: true
  belongs_to :contract_event

  enum :status, {
    STATUS_PENDING => 0,
    STATUS_DELIVERED => 1,
    STATUS_ERROR => 2
  }, validate: true

  enum :channel, {
    CHANNEL_TELEGRAM => 0
  }, validate: true

  enum :alert_type, {
    ALERT_TYPE_CONTRACT_DEPOSIT => 0,
    ALERT_TYPE_CONTRACT_WITHDRAW => 1
  }, validate: true

  validates :alert_type, presence: true
  validates :channel, presence: true
  validates :status, presence: true
  validates :telegram_chat_id, uniqueness: { scope: [:contract_event_id, :alert_type] }, allow_nil: true
  validates :user_id, uniqueness: { scope: [:contract_event_id, :alert_type] }, allow_nil: true
  validate :single_delivery_target_present

  def channel_delivery?
    telegram_chat_id.present?
  end

  def mark_delivered!
    update!(status: STATUS_DELIVERED, error_message: nil, delivered_at: Time.current)
  end

  def mark_error!(message)
    update!(status: STATUS_ERROR, error_message: message.to_s, delivered_at: nil)
  end

  private

  def single_delivery_target_present
    return if user_id.present? ^ telegram_chat_id.present?

    errors.add(:base, "must have exactly one target: user or telegram_chat_id")
  end
end
