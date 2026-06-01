# frozen_string_literal: true

class CreateHarvests < ActiveRecord::Migration[8.1]
  def change
    create_table :harvests do |t|
      t.string :transaction_hash, null: false
      t.string :block_hash, null: false
      t.bigint :block_number, null: false
      t.string :contract_address, null: false
      t.string :underlying_yield, null: false
      t.string :reward_bought, null: false
      t.string :fee_taken, null: false
      t.string :cumulative_reward_per_share, null: false
      t.string :total_supply
      t.jsonb :wallet_percentages, default: {}
      t.references :contract_event, null: true, foreign_key: true
      t.timestamps

      t.index :transaction_hash, unique: true
      t.index :block_number
      t.index :contract_address
      t.index :created_at
    end
  end
end
