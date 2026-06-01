# frozen_string_literal: true

class AddClaimToReferralRewards < ActiveRecord::Migration[8.1]
  def change
    add_reference :referral_rewards, :claim, foreign_key: true, index: { unique: true }
  end
end
