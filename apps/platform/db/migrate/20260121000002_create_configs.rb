# frozen_string_literal: true

class CreateConfigs < ActiveRecord::Migration[8.1]
  def change
    create_table :configs do |t|
      t.string :name, null: false
      t.string :value, null: false

      t.timestamps
    end

    add_index :configs, :name, unique: true
  end
end
