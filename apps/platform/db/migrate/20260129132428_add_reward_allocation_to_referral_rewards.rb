# frozen_string_literal: true

class AddRewardAllocationToReferralRewards < ActiveRecord::Migration[8.1]
  def change
    add_reference :referral_rewards, :reward_allocation, foreign_key: true, index: true unless column_exists?(:referral_rewards, :reward_allocation_id)
  end
end
