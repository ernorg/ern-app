# frozen_string_literal: true

class AddBlockTimestampToHarvests < ActiveRecord::Migration[8.1]
  def change
    add_column :harvests, :block_timestamp, :datetime
    add_index :harvests, :block_timestamp
  end
end
