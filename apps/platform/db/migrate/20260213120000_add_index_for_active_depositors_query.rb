# frozen_string_literal: true

class AddIndexForActiveDepositorsQuery < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    # Partial index to support the active_depositors_timeline query which filters
    # harvest_wallet_snapshots with balance::numeric > 0 and joins on harvests.
    # Only rows with non-zero balance are indexed, significantly reducing scan size.
    add_index :harvest_wallet_snapshots,
              %i[harvest_id wallet_address],
              where: "balance <> '0'",
              name: "index_hws_on_harvest_wallet_nonzero_balance",
              algorithm: :concurrently
  end
end
