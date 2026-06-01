class DropAddressesFromContracts < ActiveRecord::Migration[8.1]
  def change
    remove_index :contracts, :address if index_exists?(:contracts, :address)
    remove_column :contracts, :address, :string
    remove_column :contracts, :underlying_address, :string
  end
end
