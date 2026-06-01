# frozen_string_literal: true

class CreateReferrals < ActiveRecord::Migration[8.1]
  def change
    create_table :referrals do |t|
      t.references :wallet, null: false, foreign_key: true
      t.string :referral_code, null: false
      t.references :referred_by_wallet, foreign_key: { to_table: :wallets }
      t.string :action, null: false

      t.timestamps
    end

    add_index :referrals, :referral_code
  end
end
