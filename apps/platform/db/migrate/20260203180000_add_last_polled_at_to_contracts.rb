# frozen_string_literal: true

class AddLastPolledAtToContracts < ActiveRecord::Migration[8.1]
  def change
    add_column :contracts, :last_polled_at, :datetime
  end
end
