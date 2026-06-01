# frozen_string_literal: true

class AddDeploymentProgressToContracts < ActiveRecord::Migration[8.0]
  def change
    add_column :contracts, :deployment_progress, :jsonb
  end
end
