# frozen_string_literal: true

class AddOauthTokensToIdentities < ActiveRecord::Migration[8.1]
  def change
    add_column :identities, :access_token, :string
    add_column :identities, :refresh_token, :string
    add_column :identities, :token_expires_at, :datetime
  end
end
