# frozen_string_literal: true

class DropContractCaches < ActiveRecord::Migration[8.1]
  def up
    drop_table :contract_caches, if_exists: true
  end

  def down
    create_table :contract_caches do |t|
      t.string :contract_address, null: false
      t.string :name, null: false
      t.string :value, null: false
      t.timestamps

      t.index :contract_address
      t.index [ :contract_address, :name ], unique: true
    end
  end
end
