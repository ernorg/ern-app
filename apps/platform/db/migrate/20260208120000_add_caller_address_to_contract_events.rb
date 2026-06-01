# frozen_string_literal: true

class AddCallerAddressToContractEvents < ActiveRecord::Migration[8.1]
  def change
    add_column :contract_events, :caller_address, :string
    add_index :contract_events, "LOWER(caller_address)", name: "index_contract_events_on_lower_caller_address"
  end
end
