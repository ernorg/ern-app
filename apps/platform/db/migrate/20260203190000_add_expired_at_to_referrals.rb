# frozen_string_literal: true

class AddExpiredAtToReferrals < ActiveRecord::Migration[8.0]
  def change
    add_column :referrals, :expired_at, :datetime
  end
end
