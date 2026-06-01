# frozen_string_literal: true

class AddGinIndexToUsersAlertSubscriptions < ActiveRecord::Migration[8.0]
  disable_ddl_transaction!

  def change
    add_index :users,
              :alert_subscriptions,
              using: :gin,
              name: "index_users_on_alert_subscriptions",
              algorithm: :concurrently
  end
end
