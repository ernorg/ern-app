# frozen_string_literal: true

# == Schema Information
#
# Table name: harvests
# Database name: primary
#
#  id                          :bigint           not null, primary key
#  block_hash                  :string           not null
#  block_number                :bigint           not null
#  block_timestamp             :datetime
#  contract_address            :string           not null
#  contract_version            :integer          default(1), not null
#  cumulative_reward_per_share :string
#  fee_taken                   :string           not null
#  harvest_fee_bps             :integer
#  harvested_providers         :jsonb
#  reward_bought               :string           not null
#  stream_duration             :integer
#  total_supply                :string
#  transaction_hash            :string           not null
#  underlying_yield            :string           not null
#  created_at                  :datetime         not null
#  updated_at                  :datetime         not null
#  contract_event_id           :bigint
#  contract_id                 :bigint
#
# Indexes
#
#  index_harvests_on_block_number       (block_number)
#  index_harvests_on_block_timestamp    (block_timestamp)
#  index_harvests_on_contract_address   (contract_address)
#  index_harvests_on_contract_event_id  (contract_event_id)
#  index_harvests_on_contract_id        (contract_id)
#  index_harvests_on_created_at         (created_at)
#  index_harvests_on_transaction_hash   (transaction_hash) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (contract_event_id => contract_events.id)
#  fk_rails_...  (contract_id => contracts.id)
#
class Harvest < ApplicationRecord
  belongs_to :contract_event, optional: true
  belongs_to :contract, optional: true
  has_many :referral_rewards, dependent: :destroy
  has_many :wallet_snapshots, class_name: "HarvestWalletSnapshot", dependent: :destroy

  validates :transaction_hash, presence: true, uniqueness: true
  validates :block_hash, presence: true
  validates :block_number, presence: true
  validates :contract_address, presence: true
  validates :underlying_yield, presence: true
  validates :reward_bought, presence: true
  validates :fee_taken, presence: true
  validates :cumulative_reward_per_share, presence: true, if: -> { contract_version == 1 }
  validates :contract_version, presence: true, inclusion: { in: [1, 2] }

  scope :recent, -> { order(block_timestamp: :desc, block_number: :desc, created_at: :desc) }
  scope :for_contract, ->(address) { where(contract_address: address.downcase) }

  # Helper methods to convert string amounts to integers
  def underlying_yield_int
    underlying_yield.to_i
  end

  def reward_bought_int
    reward_bought.to_i
  end

  def fee_taken_int
    fee_taken.to_i
  end

  def cumulative_reward_per_share_int
    cumulative_reward_per_share.to_i
  end

  def total_supply_int
    total_supply&.to_i || 0
  end

  # V1: rewardReceived - protocolFee - 1 (contract reserves 1 wei for rounding safety)
  # V2: rewardBought - feeTaken (no -1 adjustment in V2)
  def user_rewards
    if contract_version == 2
      reward_bought_int - fee_taken_int
    else
      reward_bought_int - fee_taken_int - 1
    end
  end

  # Derive the harvest fee in basis points from on-chain values:
  # Solidity: protocolFee = (rewardReceived * harvestFee) / 10000
  # So:       harvestFee  = (protocolFee * 10000) / rewardReceived
  # Persisted on the record; falls back to computing from fee_taken/reward_bought
  def harvest_fee_bps
    super || computed_harvest_fee_bps
  end

  private

  def computed_harvest_fee_bps
    return 0 if reward_bought_int.zero?

    (fee_taken_int * 10_000) / reward_bought_int
  end
end
