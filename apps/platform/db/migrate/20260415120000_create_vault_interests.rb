# frozen_string_literal: true

class CreateVaultInterests < ActiveRecord::Migration[8.1]
  def change
    create_table :vault_interests do |t|
      t.string :email, null: false
      t.references :contract, null: false, foreign_key: true
      t.timestamps
    end

    add_index :vault_interests, [:email, :contract_id], unique: true
  end
end
