# frozen_string_literal: true

class AddDeprecatedToContracts < ActiveRecord::Migration[8.0]
  def change
    add_column :contracts, :deprecated, :boolean, default: false, null: false
  end
end
