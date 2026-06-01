# frozen_string_literal: true

class AddV2FieldsToContracts < ActiveRecord::Migration[8.1]
  def change
    add_column :contracts, :reward_duration, :integer
    add_column :contracts, :protocol_fee_bps, :integer
  end
end
