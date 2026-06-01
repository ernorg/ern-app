# frozen_string_literal: true

class AddLockedToReferralIdToWallets < ActiveRecord::Migration[8.1]
  def change
    add_reference :wallets, :locked_to_referral, foreign_key: { to_table: :referrals }, null: true
  end
end
