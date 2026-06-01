# frozen_string_literal: true

class AddLockedToReferralAtToWallets < ActiveRecord::Migration[8.1]
  def change
    add_column :wallets, :locked_to_referral_at, :datetime
  end
end
