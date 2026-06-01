# frozen_string_literal: true

class CreateWallets < ActiveRecord::Migration[8.1]
  def change
    create_table :wallets do |t|
      t.string :address, null: false
      t.boolean :admin, default: false, null: false
      t.string :referral_code, null: false

      t.timestamps
    end

    add_index :wallets, :address, unique: true
    add_index :wallets, :referral_code, unique: true
  end
end
