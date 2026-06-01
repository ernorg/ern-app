# frozen_string_literal: true

class AddLastConnectAtAndLastIpToWallets < ActiveRecord::Migration[8.1]
  def change
    add_column :wallets, :last_connect_at, :datetime
    add_column :wallets, :last_ip, :string
  end
end
