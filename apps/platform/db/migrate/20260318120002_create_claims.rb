# frozen_string_literal: true

class CreateClaims < ActiveRecord::Migration[8.1]
  def change
    create_table :claims do |t|
      t.references :contract, null: false, foreign_key: true
      t.string :wallet_address, null: false
      t.string :amount, null: false
      t.string :transaction_hash, null: false
      t.bigint :block_number, null: false
      t.datetime :block_timestamp
      t.references :contract_event, foreign_key: true
      t.timestamps
    end

    add_index :claims, :transaction_hash, unique: true
    add_index :claims, [:contract_id, :wallet_address]
    add_index :claims, :block_timestamp
  end
end
