# frozen_string_literal: true

class CreateRewardAllocations < ActiveRecord::Migration[8.1]
  def change
    create_table :reward_allocations do |t|
      t.string :transaction_hash
      t.string :status, null: false, default: "pending"
      t.string :total_amount, null: false
      t.integer :allocations_count, null: false
      t.jsonb :allocations_data, default: {}
      t.text :error_message
      t.datetime :submitted_at
      t.datetime :confirmed_at

      t.timestamps
    end unless table_exists?(:reward_allocations)

    add_index :reward_allocations, :status unless index_exists?(:reward_allocations, :status)
    add_index :reward_allocations, :transaction_hash, unique: true, where: "transaction_hash IS NOT NULL" unless index_exists?(:reward_allocations, :transaction_hash, unique: true, where: "transaction_hash IS NOT NULL")
  end
end
