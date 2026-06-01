# frozen_string_literal: true

class AddProfileFieldsToUsers < ActiveRecord::Migration[8.1]
  def change
    change_table :users, bulk: true do |t|
      t.string :wallet_address
      t.string :display_name
      t.string :linear_id
      t.string :linear_name
      t.string :github_login
    end
  end
end
