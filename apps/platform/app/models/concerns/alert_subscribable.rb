# frozen_string_literal: true

module AlertSubscribable
  extend ActiveSupport::Concern

  ALERT_SUBSCRIPTION_OPTIONS = %w[contract.deposit contract.withdraw].freeze

  included do
    validate :validate_alert_subscriptions
  end

  def subscribed_to_alert?(alert_name)
    Array(alert_subscriptions).include?(alert_name)
  end

  private

  def validate_alert_subscriptions
    subscriptions = alert_subscriptions
    unless subscriptions.is_a?(Array)
      errors.add(:alert_subscriptions, "must be an array")
      return
    end

    invalid = subscriptions.uniq - ALERT_SUBSCRIPTION_OPTIONS
    return if invalid.empty?

    errors.add(:alert_subscriptions, "contains unsupported alerts: #{invalid.join(', ')}")
  end
end
