# frozen_string_literal: true

class CreateUsersAndUserRoles < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      t.string :email, null: false
      t.string :name
      t.string :avatar_url
      t.string :last_ip
      t.datetime :last_sign_in_at
      t.timestamps
    end

    add_index :users, :email, unique: true

    create_table :roles, if_not_exists: true do |t|
      t.string :name, null: false
      t.string :description
      t.timestamps
    end

    add_index :roles, :name, unique: true, if_not_exists: true

    create_table :user_roles do |t|
      t.references :user, null: false, foreign_key: true
      t.references :role, null: false, foreign_key: true
      t.timestamps
    end

    add_index :user_roles, [ :user_id, :role_id ], unique: true

    add_reference :notes, :author_user, foreign_key: { to_table: :users }, null: true

    drop_table :wallet_roles, if_exists: true do |t|
      t.bigint :role_id, null: false
      t.bigint :wallet_id, null: false
      t.timestamps
    end
  end
end
