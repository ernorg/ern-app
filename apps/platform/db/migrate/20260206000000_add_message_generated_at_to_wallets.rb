# frozen_string_literal: true

class AddMessageGeneratedAtToWallets < ActiveRecord::Migration[8.1]
  def change
    add_column :wallets, :message_generated_at, :datetime
  end
end
