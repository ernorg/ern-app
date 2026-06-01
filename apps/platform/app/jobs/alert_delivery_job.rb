# frozen_string_literal: true

require "json"
require "net/http"
require "uri"

class AlertDeliveryJob < ApplicationJob
  queue_as :default
  limits_concurrency to: 1, key: ->(alert_delivery_id) { "alert_delivery:#{alert_delivery_id}" }, on_conflict: :discard
  retry_on StandardError, wait: :polynomially_longer, attempts: 5

  def perform(alert_delivery_id)
    alert_delivery = AlertDelivery.find_by(id: alert_delivery_id)
    return unless alert_delivery
    return if alert_delivery.delivered?

    unless Config.get_bool("alerts_telegram_enabled", default: false)
      alert_delivery.mark_error!("Telegram alerts are disabled")
      return
    end

    contract_event = ContractEvent.find_by(id: alert_delivery.contract_event_id)
    unless contract_event
      alert_delivery.mark_error!("Contract event not found")
      return
    end

    subscription_alert_type = alert_delivery.alert_type.tr("_", ".")
    chat_id = resolve_chat_id(alert_delivery, subscription_alert_type)
    return if chat_id.blank?

    alert_delivery.update!(channel: :telegram)
    send_telegram_message(chat_id, build_message(subscription_alert_type, contract_event))
    alert_delivery.mark_delivered!
  rescue StandardError => e
    alert_delivery&.mark_error!(e.message)
    raise
  end

  private

  def resolve_chat_id(alert_delivery, subscription_alert_type)
    return alert_delivery.telegram_chat_id if alert_delivery.channel_delivery?

    user = User.find_by(id: alert_delivery.user_id)
    unless user
      alert_delivery.mark_error!("User not found")
      return
    end

    ensure_telegram_sync!(user)
    if user.telegram_user_id.blank?
      alert_delivery.mark_error!("User has no linked Telegram account")
      return
    end

    unless user.subscribed_to_alert?(subscription_alert_type)
      alert_delivery.mark_error!("User is no longer subscribed to this alert type")
      return
    end

    user.telegram_user_id
  end

  def ensure_telegram_sync!(user)
    return if telegram_sync_recent?(user)

    result = FetchTelegramIntegrationFromToolsApi.call(user.email)
    raise result.error if result.failed?

    if result.linked
      user.update!(
        telegram_user_id: result.telegram_user_id,
        telegram_username: result.telegram_username,
        telegram_first_name: result.telegram_first_name,
        telegram_synced_at: Time.current
      )
      return
    end

    user.update!(
      telegram_user_id: nil,
      telegram_username: nil,
      telegram_first_name: nil,
      telegram_synced_at: Time.current
    )
  end

  def telegram_sync_recent?(user)
    synced_at = user.telegram_synced_at
    return false if synced_at.blank?

    ttl_hours = [Config.get_int("alerts_telegram_sync_ttl_hours", default: 168), 0].max
    return false if ttl_hours.zero?

    synced_at > ttl_hours.hours.ago
  end

  def build_message(alert_type, contract_event)
    tx_url = transaction_url(contract_event.transaction_hash)
    amount = amount_with_token(contract_event)

    case alert_type
    when "contract.deposit"
      <<~MSG.strip
        New deposit detected
        Amount: #{amount}
        Tx: #{tx_url}
      MSG
    when "contract.withdraw"
      <<~MSG.strip
        New withdraw detected
        Amount: #{amount}
        Tx: #{tx_url}
      MSG
    else
      "New alert: #{alert_type} (tx: #{tx_url})"
    end
  end

  def transaction_url(transaction_hash)
    explorer_url_base = Config.get("explorer_url_base", default: "https://etherscan.io").to_s.delete_suffix("/")
    "#{explorer_url_base}/tx/#{transaction_hash}"
  end

  def amount_with_token(contract_event)
    contract = Contract.find_by_address(contract_event.contract_address)
    amount = format_token_amount(contract_event.args["amount"], contract&.decimals || 18)
    token = contract&.underlying_asset || "TOKENS"
    "#{amount} #{token}"
  end

  def format_token_amount(raw_amount, decimals)
    raw = raw_amount.to_s
    return "0" if raw.blank? || raw == "0"

    decimals = [decimals.to_i, 0].max
    return raw.sub(/\A0+(?=\d)/, "") if decimals.zero?

    padded = raw.rjust(decimals + 1, "0")
    whole = padded[0...-decimals]
    fraction = padded[-decimals..].sub(/0+\z/, "")

    return whole if fraction.blank?

    "#{whole}.#{fraction}"
  end

  def send_telegram_message(chat_id, text)
    bot_token = ENV["TELEGRAM_BOT_TOKEN"].to_s.strip
    raise "TELEGRAM_BOT_TOKEN is not configured" if bot_token.blank?

    uri = URI.parse("https://api.telegram.org/bot#{bot_token}/sendMessage")
    request = Net::HTTP::Post.new(uri)
    request["Content-Type"] = "application/json"
    request.body = {
      chat_id:,
      text:,
      link_preview_options: {
        is_disabled: true
      }
    }.to_json

    response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 5, read_timeout: 10) do |http|
      http.request(request)
    end

    raise "Telegram delivery failed (HTTP #{response.code}): #{response.body}" unless response.is_a?(Net::HTTPSuccess)

    payload = JSON.parse(response.body)
    return if payload["ok"] == true

    error_code = payload["error_code"]
    description = payload["description"]
    raise "Telegram delivery failed (API #{error_code}): #{description}"
  rescue JSON::ParserError => e
    raise "Telegram delivery failed: invalid JSON response (#{e.message})"
  end
end
