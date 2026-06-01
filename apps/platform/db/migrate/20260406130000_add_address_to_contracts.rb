# frozen_string_literal: true

class AddAddressToContracts < ActiveRecord::Migration[8.1]
  class ContractRecord < ApplicationRecord
    self.table_name = "contracts"
  end

  def up
    add_column :contracts, :address, :string

    zero_address = "0x#{"0" * 40}"

    ContractRecord.reset_column_information
    ContractRecord.find_each do |contract|
      next if contract.address.present?

      env_key = "VITE_#{contract.name.to_s.underscore.upcase}_ADDRESS"
      raw_value = ENV[env_key]
      normalized = raw_value.to_s.downcase.strip
      next if normalized.blank? || normalized == zero_address

      unless normalized.match?(/\A0x[0-9a-f]{40}\z/)
        raise "Invalid Ethereum address for #{env_key}: #{raw_value.inspect}"
      end

      contract.update_columns(address: normalized)
    end

    add_index :contracts, "LOWER(address)", unique: true, where: "address IS NOT NULL", name: "index_contracts_on_lower_address"
  end

  def down
    remove_index :contracts, name: "index_contracts_on_lower_address"
    remove_column :contracts, :address
  end
end
