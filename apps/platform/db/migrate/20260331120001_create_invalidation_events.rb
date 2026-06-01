# frozen_string_literal: true

class CreateInvalidationEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :invalidation_events do |t|
      t.text :locale, null: false
      t.timestamp :created_at, null: false, default: -> { "CURRENT_TIMESTAMP" }
      t.timestamp :delivered_at
      t.integer :attempts, null: false, default: 0
      t.timestamp :marketing_delivered_at
      t.integer :marketing_attempts, null: false, default: 0
    end

    add_index :invalidation_events, :delivered_at,
              where: "delivered_at IS NULL",
              name: "invalidation_events_pending_idx"
  end
end
