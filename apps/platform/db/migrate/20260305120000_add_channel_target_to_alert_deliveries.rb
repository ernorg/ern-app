# frozen_string_literal: true

class AddChannelTargetToAlertDeliveries < ActiveRecord::Migration[8.0]
  def change
    add_column :alert_deliveries, :telegram_chat_id, :string

    change_column_null :alert_deliveries, :user_id, true

    remove_index :alert_deliveries, name: "index_alert_deliveries_on_user_id_and_contract_event_id"

    add_index :alert_deliveries,
              [:user_id, :contract_event_id, :alert_type],
              unique: true,
              where: "user_id IS NOT NULL",
              name: "index_alert_deliveries_on_user_event_type"
    add_index :alert_deliveries,
              [:telegram_chat_id, :contract_event_id, :alert_type],
              unique: true,
              where: "telegram_chat_id IS NOT NULL",
              name: "index_alert_deliveries_on_tg_chat_event_type"
  end
end
