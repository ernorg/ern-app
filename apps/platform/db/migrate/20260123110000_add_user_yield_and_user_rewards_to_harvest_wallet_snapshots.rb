# frozen_string_literal: true

class AddUserYieldAndUserRewardsToHarvestWalletSnapshots < ActiveRecord::Migration[8.1]
  def change
    add_column :harvest_wallet_snapshots, :user_yield, :string
    add_column :harvest_wallet_snapshots, :user_rewards, :string
  end
end
