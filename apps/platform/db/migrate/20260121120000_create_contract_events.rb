# frozen_string_literal: true

class CreateContractEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :contract_events do |t|
      t.string :event_name, null: false
      t.string :transaction_hash, null: false
      t.string :block_hash, null: false
      t.bigint :block_number, null: false
      t.integer :log_index, null: false
      t.string :contract_address, null: false
      t.jsonb :args, default: {}
      t.jsonb :raw_data, default: {}
      t.datetime :processed_at
      t.timestamps

      t.index [ :transaction_hash, :log_index ], unique: true
      t.index [ :event_name ]
      t.index [ :block_number ]
      t.index [ :contract_address ]
      t.index [ :processed_at ]
    end
  end
end
