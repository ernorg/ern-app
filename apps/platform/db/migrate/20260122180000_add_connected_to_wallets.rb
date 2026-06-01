# frozen_string_literal: true

class AddConnectedToWallets < ActiveRecord::Migration[8.0]
  def change
    add_column :wallets, :first_connected_at, :datetime
  end
end
