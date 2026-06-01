# frozen_string_literal: true

# Materialized, denormalized projection of RewardsClaimed contract events.
#
# Every field here already exists on the source ContractEvent (event_name = "RewardsClaimed"),
# but Claim adds:
#   - Typed contract_id FK (ContractEvent only stores contract_address as a string)
#   - Wallet-centric scopes with normalized addresses for fast per-wallet queries
#   - has_one :referral_reward — drives the entire V2 referral reward pipeline
#     (CalculateV2ReferralRewardsService iterates claims without referral rewards)
#   - amount as a proper column for SQL aggregation (vs JSONB extraction on ContractEvent)
#   - Unique contract_event_id index guaranteeing one Claim per event (dedup)
#
# Used by earnings_controller, dashboard_controller, admin/wallets_controller,
# share_controller, and CalculateV2ReferralRewardsService.

# == Schema Information
#
# Table name: claims
# Database name: primary
#
#  id                :bigint           not null, primary key
#  amount            :string           not null
#  block_number      :bigint           not null
#  block_timestamp   :datetime
#  transaction_hash  :string           not null
#  wallet_address    :string           not null
#  created_at        :datetime         not null
#  updated_at        :datetime         not null
#  contract_event_id :bigint
#  contract_id       :bigint           not null
#
# Indexes
#
#  index_claims_on_block_timestamp                   (block_timestamp)
#  index_claims_on_contract_event_id                 (contract_event_id) UNIQUE
#  index_claims_on_contract_id                       (contract_id)
#  index_claims_on_contract_id_and_wallet_address    (contract_id,wallet_address)
#  index_claims_on_transaction_hash_and_contract_id  (transaction_hash,contract_id)
#
# Foreign Keys
#
#  fk_rails_...  (contract_event_id => contract_events.id)
#  fk_rails_...  (contract_id => contracts.id)
#
class Claim < ApplicationRecord
  belongs_to :contract
  belongs_to :contract_event, optional: true
  has_one :referral_reward, dependent: :nullify

  validates :wallet_address, :amount, :transaction_hash, :block_number, presence: true
  validates :contract_event_id, uniqueness: true, allow_nil: true

  before_validation :normalize_wallet_address

  scope :for_wallet, ->(addr) { where("LOWER(wallet_address) = ?", addr.to_s.downcase) }
  scope :recent, -> { order(block_timestamp: :desc) }
  scope :since, ->(time) { where(block_timestamp: time..) }

  def amount_int
    amount.to_i
  end

  private

  def normalize_wallet_address
    return if wallet_address.blank?

    self.wallet_address = wallet_address.downcase.strip
  end
end
