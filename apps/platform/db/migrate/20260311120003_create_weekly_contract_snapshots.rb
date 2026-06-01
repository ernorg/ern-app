# frozen_string_literal: true

class CreateWeeklyContractSnapshots < ActiveRecord::Migration[8.0]
  def change
    create_table :weekly_contract_snapshots do |t|
      t.references :contract, null: false, foreign_key: true
      t.date :week_start, null: false
      t.decimal :blended_apy, null: false
      t.decimal :counterparty_asset_price, null: false
      t.jsonb :provider_apys, null: false, default: []
      t.jsonb :provider_allocations, null: false, default: []

      t.timestamps
    end

    add_index :weekly_contract_snapshots,
              %i[contract_id week_start],
              unique: true,
              name: "idx_weekly_contract_snapshots_contract_week"
  end
end
