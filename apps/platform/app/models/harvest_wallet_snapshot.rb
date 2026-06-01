# frozen_string_literal: true

# == Schema Information
#
# Table name: harvest_wallet_snapshots
# Database name: primary
#
#  id             :bigint           not null, primary key
#  balance        :string           not null
#  user_rewards   :string
#  user_yield     :string
#  wallet_address :string           not null
#  created_at     :datetime         not null
#  updated_at     :datetime         not null
#  harvest_id     :bigint           not null
#
# Indexes
#
#  index_harvest_wallet_snapshots_on_harvest_id            (harvest_id)
#  index_harvest_wallet_snapshots_on_lower_wallet_address  (lower((wallet_address)::text))
#  index_harvest_wallet_snapshots_unique                   (harvest_id,wallet_address) UNIQUE
#  index_hws_on_harvest_wallet_nonzero_balance             (harvest_id,wallet_address) WHERE ((balance)::text <> '0'::text)
#
# Foreign Keys
#
#  fk_rails_...  (harvest_id => harvests.id)
#
# V1 snapshots include balance, user_yield, and user_rewards.
# V2 snapshots store balance only (wallet-level earnings use Claim records).
class HarvestWalletSnapshot < ApplicationRecord
  belongs_to :harvest

  validates :wallet_address, presence: true, uniqueness: { scope: :harvest_id }
  validates :balance, presence: true

  before_validation :normalize_wallet_address

  scope :for_wallet, ->(address) { where("LOWER(wallet_address) = ?", address.to_s.downcase) }

  validates :user_yield, presence: true, allow_nil: true
  validates :user_rewards, presence: true, allow_nil: true

  def balance_int
    balance.to_i
  end

  def user_yield_int
    user_yield&.to_i || 0
  end

  def user_rewards_int
    user_rewards&.to_i || 0
  end

  # Calculate percentage of total supply
  def percentage
    return 0 if harvest.total_supply_int.zero?

    (balance_int.to_f / harvest.total_supply_int * 100)
  end

  private

  def normalize_wallet_address
    return if wallet_address.blank?

    self.wallet_address = Wallet.normalize_address(wallet_address)
  end
end
