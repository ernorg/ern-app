# frozen_string_literal: true

# NOTE: As of now this job is not wired by subscribers. Event subscribers dispatch
# through `AlertChannelDispatcherJob`; keep this job as a user-scoped fallback.
class AlertEventDispatcherJob < ApplicationJob
  queue_as :default

  def perform(alert_type, contract_event_id)
    return unless Config.get_bool("alerts_telegram_enabled", default: false)
    return unless User::ALERT_SUBSCRIPTION_OPTIONS.include?(alert_type)
    alert_type_key = alert_type.tr(".", "_").to_sym
    return unless AlertDelivery.alert_types.key?(alert_type_key.to_s)

    contract_event = ContractEvent.find_by(id: contract_event_id)
    return unless contract_event

    User.where("alert_subscriptions @> ?", [alert_type].to_json).find_each do |user|
      alert_delivery = AlertDelivery.create_or_find_by!(user:, contract_event:, alert_type: alert_type_key) do |delivery|
        delivery.status = :pending
      end

      next unless alert_delivery.pending?

      AlertDeliveryJob.perform_later(alert_delivery.id)
    end
  end
end
