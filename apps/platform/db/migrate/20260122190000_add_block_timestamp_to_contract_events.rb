# frozen_string_literal: true

class AddBlockTimestampToContractEvents < ActiveRecord::Migration[8.0]
  def change
    add_column :contract_events, :block_timestamp, :datetime
    add_index :contract_events, :block_timestamp
  end
end
