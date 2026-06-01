# frozen_string_literal: true

class CreateTranslations < ActiveRecord::Migration[8.1]
  def change
    create_table :translations do |t|
      t.text :key, null: false
      t.text :locale, null: false
      t.text :value, null: false, default: ""
      t.text :updated_by
      t.timestamp :updated_at, null: false, default: -> { "CURRENT_TIMESTAMP" }
    end

    add_index :translations, %i[key locale], unique: true, name: "translations_key_locale_unique"
    add_index :translations, :locale, name: "translations_locale_idx"
    add_index :translations, :key, name: "translations_key_idx"
  end
end
