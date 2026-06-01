# frozen_string_literal: true

class AlertChannelDispatcherJob < ApplicationJob
  queue_as :default

  def perform(alert_type, contract_event_id, telegram_channel_id)
    return unless Config.get_bool("alerts_telegram_enabled", default: false)
    return unless User::ALERT_SUBSCRIPTION_OPTIONS.include?(alert_type)

    alert_type_key = alert_type.tr(".", "_").to_sym
    return unless AlertDelivery.alert_types.key?(alert_type_key.to_s)

    channel_id = telegram_channel_id.to_s.strip
    return if channel_id.blank?

    contract_event = ContractEvent.find_by(id: contract_event_id)
    return unless contract_event

    alert_delivery = AlertDelivery.create_or_find_by!(
      telegram_chat_id: channel_id,
      contract_event:,
      alert_type: alert_type_key
    ) do |delivery|
      delivery.status = :pending
    end

    AlertDeliveryJob.perform_later(alert_delivery.id) if alert_delivery.pending?
  end
end
