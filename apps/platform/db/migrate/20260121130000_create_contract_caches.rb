# frozen_string_literal: true

class CreateContractCaches < ActiveRecord::Migration[8.1]
  def change
    create_table :contract_caches do |t|
      t.string :contract_address, null: false
      t.string :name, null: false
      t.string :value, null: false
      t.timestamps

      t.index [ :contract_address, :name ], unique: true
      t.index [ :contract_address ]
    end
  end
end
