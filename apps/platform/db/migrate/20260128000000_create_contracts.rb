# frozen_string_literal: true

class CreateContracts < ActiveRecord::Migration[8.1]
  def changeContractEventPollerJob
    create_table :contracts do |t|
      t.string :address, null: false
      t.string :name, null: false
      t.string :underlying_asset, null: false
      t.string :underlying_address, null: false
      t.integer :decimals, default: 6, null: false
      t.boolean :active, default: true, null: false
      t.bigint :start_block, default: 0, null: false
      # Cache values (previously in contract_caches table)
      t.string :total_assets
      t.bigint :last_indexed_block, default: 0, null: false
      t.datetime :last_harvest_at
      t.timestamps

      t.index :address, unique: true
      t.index :name, unique: true
      t.index :underlying_asset
      t.index :active
    end
  end
end
