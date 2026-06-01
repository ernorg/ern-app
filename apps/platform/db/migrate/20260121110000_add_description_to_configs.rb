# frozen_string_literal: true

class AddDescriptionToConfigs < ActiveRecord::Migration[8.1]
  def change
    add_column :configs, :description, :string
  end
end
