# frozen_string_literal: true

class AddOwnerAddressToContractEvents < ActiveRecord::Migration[8.1]
  def up
    add_column :contract_events, :owner_address, :string
    add_index :contract_events, "LOWER(owner_address)", name: :index_contract_events_on_lower_owner_address

    execute <<~SQL
      UPDATE contract_events
      SET owner_address = LOWER(
        COALESCE(
          NULLIF(args->>'owner', ''),
          NULLIF(args->>'user', ''),
          NULLIF(caller_address, '')
        )
      )
      WHERE owner_address IS NULL
    SQL
  end

  def down
    remove_index :contract_events, name: :index_contract_events_on_lower_owner_address if index_exists?(:contract_events, name: :index_contract_events_on_lower_owner_address)
    remove_column :contract_events, :owner_address
  end
end
