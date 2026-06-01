# frozen_string_literal: true

class CreateTelegramLinkTokens < ActiveRecord::Migration[8.1]
  def change
    create_table :telegram_link_tokens, id: false do |t|
      t.string :token, null: false, primary_key: true
      t.references :user, null: false, foreign_key: true
      t.timestamp :expires_at, null: false
      t.timestamp :consumed_at
      t.string :created_ip
      t.timestamp :created_at, null: false, default: -> { "CURRENT_TIMESTAMP" }
    end
  end
end
