# frozen_string_literal: true

class CreateReferralRewards < ActiveRecord::Migration[8.1]
  def change
    create_table :referral_rewards do |t|
      t.references :referrer_wallet, null: false, foreign_key: { to_table: :wallets }
      t.references :referred_wallet, null: false, foreign_key: { to_table: :wallets }
      t.references :harvest, null: false, foreign_key: true
      t.string :amount, null: false
      t.timestamps

      t.index [ :referrer_wallet_id, :harvest_id, :referred_wallet_id ], unique: true, name: "index_referral_rewards_unique"
    end
  end
end
