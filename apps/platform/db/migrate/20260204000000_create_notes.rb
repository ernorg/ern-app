# frozen_string_literal: true

class CreateNotes < ActiveRecord::Migration[8.1]
  def change
    create_table :notes do |t|
      t.references :notable, polymorphic: true, null: false
      t.references :author_wallet, null: false, foreign_key: { to_table: :wallets }
      t.text :content, null: false

      t.timestamps
    end

    add_index :notes, [ :notable_type, :notable_id, :created_at ]
  end
end
