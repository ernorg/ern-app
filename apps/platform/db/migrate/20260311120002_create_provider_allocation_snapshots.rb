# frozen_string_literal: true

class CreateProviderAllocationSnapshots < ActiveRecord::Migration[8.0]
  def change
    create_table :provider_allocation_snapshots do |t|
      t.references :contract, null: false, foreign_key: true, index: false
      t.jsonb :allocations, null: false
      t.datetime :effective_from, null: false
      t.string :source, null: false, default: "manual"

      t.timestamps
    end

    add_index :provider_allocation_snapshots,
              %i[contract_id effective_from],
              unique: true,
              name: "idx_provider_alloc_contract_effective"
  end
end
