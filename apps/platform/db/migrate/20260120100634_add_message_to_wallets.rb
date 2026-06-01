# frozen_string_literal: true

class AddMessageToWallets < ActiveRecord::Migration[8.1]
  def change
    add_column :wallets, :message, :string
  end
end
