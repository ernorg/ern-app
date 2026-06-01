# frozen_string_literal: true

class AddLockedToReferrals < ActiveRecord::Migration[8.1]
  def change
    add_column :referrals, :locked, :boolean, default: false, null: false
    add_index :referrals, :wallet_id, unique: true, where: "locked = true", name: "index_referrals_on_wallet_id_locked"
  end
end
