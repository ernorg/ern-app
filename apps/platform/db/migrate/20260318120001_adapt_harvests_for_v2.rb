# frozen_string_literal: true

class AdaptHarvestsForV2 < ActiveRecord::Migration[8.1]
  def change
    change_column_null :harvests, :cumulative_reward_per_share, true
    add_column :harvests, :stream_duration, :integer
    add_column :harvests, :harvested_providers, :jsonb, default: []
    add_column :harvests, :contract_version, :integer, default: 1, null: false
    add_reference :harvests, :contract, foreign_key: true
  end
end
