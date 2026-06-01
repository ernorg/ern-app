# frozen_string_literal: true

class ChangeIdentityTokensToTextForEncryption < ActiveRecord::Migration[8.1]
  def up
    change_column :identities, :access_token, :text
    change_column :identities, :refresh_token, :text
  end

  def down
    change_column :identities, :access_token, :string
    change_column :identities, :refresh_token, :string
  end
end
