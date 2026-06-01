# frozen_string_literal: true

class UpdateReferralRewardsForV2 < ActiveRecord::Migration[8.1]
  def change
    change_column_null :referral_rewards, :harvest_id, true
    add_reference :referral_rewards, :contract, foreign_key: true
  end
end
