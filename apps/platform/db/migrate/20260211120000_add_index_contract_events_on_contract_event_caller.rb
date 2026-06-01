# frozen_string_literal: true

class AddIndexContractEventsOnContractEventCaller < ActiveRecord::Migration[8.0]
  disable_ddl_transaction!

  def change
    add_index :contract_events,
              %i[contract_address event_name caller_address],
              name: "index_contract_events_on_contract_event_caller",
              algorithm: :concurrently
  end
end
