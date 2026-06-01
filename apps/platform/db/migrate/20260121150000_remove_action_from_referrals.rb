# frozen_string_literal: true

class RemoveActionFromReferrals < ActiveRecord::Migration[8.1]
  def change
    # Remove composite index if it exists
    remove_index :referrals, name: "index_referrals_on_wallet_id_and_action" if index_exists?(:referrals, [ :wallet_id, :action ], name: "index_referrals_on_wallet_id_and_action")

    # Remove the action column
    remove_column :referrals, :action, :string

    # Remove existing non-unique index on wallet_id
    remove_index :referrals, :wallet_id if index_exists?(:referrals, :wallet_id)

    # Add unique index on wallet_id
    add_index :referrals, :wallet_id, unique: true
  end
end
