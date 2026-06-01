# frozen_string_literal: true

class AddAlertSubscriptionsAndTelegramIdentityToUsers < ActiveRecord::Migration[8.0]
  def change
    add_column :users, :alert_subscriptions, :jsonb, default: [], null: false
    add_column :users, :telegram_user_id, :string
    add_column :users, :telegram_username, :string
    add_column :users, :telegram_first_name, :string
    add_column :users, :telegram_synced_at, :datetime

    add_index :users, :telegram_user_id, unique: true
  end
end
