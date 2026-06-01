# frozen_string_literal: true

class HardenClaimUniqueness < ActiveRecord::Migration[8.1]
  def change
    remove_index :claims, :transaction_hash if index_exists?(:claims, :transaction_hash, unique: true)

    if index_exists?(:claims, :contract_event_id)
      remove_index :claims, :contract_event_id
    end

    add_index :claims, :contract_event_id, unique: true
    add_index :claims, [:transaction_hash, :contract_id]
  end
end
