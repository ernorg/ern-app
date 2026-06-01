# frozen_string_literal: true

class AddVersionAndProvidersToContracts < ActiveRecord::Migration[8.0]
  def change
    add_column :contracts, :contract_version, :integer, null: false, default: 1
    add_column :contracts, :counterparty_asset, :string, null: false, default: "BTC"
    add_column :contracts, :slug, :string
    add_index :contracts, :slug, unique: true
  end
end
