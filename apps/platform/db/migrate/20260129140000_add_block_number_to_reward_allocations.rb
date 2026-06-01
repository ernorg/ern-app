# frozen_string_literal: true

class AddBlockNumberToRewardAllocations < ActiveRecord::Migration[8.0]
  def change
    add_column :reward_allocations, :block_number, :bigint unless column_exists?(:reward_allocations, :block_number)
    add_index :reward_allocations, :block_number unless index_exists?(:reward_allocations, :block_number)
  end
end
