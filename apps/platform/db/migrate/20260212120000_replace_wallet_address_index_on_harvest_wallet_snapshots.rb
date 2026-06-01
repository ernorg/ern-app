# frozen_string_literal: true

class ReplaceWalletAddressIndexOnHarvestWalletSnapshots < ActiveRecord::Migration[8.0]
  disable_ddl_transaction!

  def change
    remove_index :harvest_wallet_snapshots, :wallet_address,
      name: "index_harvest_wallet_snapshots_on_wallet_address",
      algorithm: :concurrently

    add_index :harvest_wallet_snapshots, "LOWER(wallet_address)",
      name: "index_harvest_wallet_snapshots_on_lower_wallet_address",
      algorithm: :concurrently
  end
end
