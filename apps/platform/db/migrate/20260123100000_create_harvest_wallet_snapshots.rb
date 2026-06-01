# frozen_string_literal: true

class CreateHarvestWalletSnapshots < ActiveRecord::Migration[8.1]
  def change
    create_table :harvest_wallet_snapshots do |t|
      t.references :harvest, null: false, foreign_key: true
      t.string :wallet_address, null: false
      t.string :balance, null: false

      t.timestamps
    end

    add_index :harvest_wallet_snapshots, :wallet_address
    add_index :harvest_wallet_snapshots, [ :harvest_id, :wallet_address ], unique: true, name: "index_harvest_wallet_snapshots_unique"

    remove_column :harvests, :wallet_percentages, :jsonb
  end
end
