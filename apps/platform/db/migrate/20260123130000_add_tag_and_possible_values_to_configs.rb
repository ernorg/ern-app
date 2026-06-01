# frozen_string_literal: true

class AddTagAndPossibleValuesToConfigs < ActiveRecord::Migration[8.1]
  def change
    add_column :configs, :tag, :string
    add_column :configs, :possible_values, :text, array: true, default: []

    add_index :configs, :tag
  end
end
