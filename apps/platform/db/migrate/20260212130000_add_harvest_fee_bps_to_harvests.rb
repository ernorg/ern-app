# frozen_string_literal: true

class AddHarvestFeeBpsToHarvests < ActiveRecord::Migration[8.1]
  def change
    add_column :harvests, :harvest_fee_bps, :integer
  end
end
