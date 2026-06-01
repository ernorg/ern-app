# frozen_string_literal: true

class CreateAlertDeliveries < ActiveRecord::Migration[8.0]
  def change
    create_table :alert_deliveries do |t|
      t.references :user, null: false, foreign_key: true
      t.references :contract_event, null: false, foreign_key: true
      t.integer :alert_type, null: false
      t.integer :channel, null: true, default: 0
      t.integer :status, null: false, default: 0
      t.text :error_message
      t.datetime :delivered_at

      t.timestamps
    end

    add_index :alert_deliveries, :status
    add_index :alert_deliveries, :created_at
    add_index :alert_deliveries, [:user_id, :contract_event_id], unique: true
  end
end
