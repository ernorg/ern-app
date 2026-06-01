# frozen_string_literal: true

# == Schema Information
#
# Table name: referral_rewards
# Database name: primary
#
#  id                   :bigint           not null, primary key
#  amount               :string           not null
#  created_at           :datetime         not null
#  updated_at           :datetime         not null
#  claim_id             :bigint
#  contract_id          :bigint
#  harvest_id           :bigint
#  referred_wallet_id   :bigint           not null
#  referrer_wallet_id   :bigint           not null
#  reward_allocation_id :bigint
#
# Indexes
#
#  index_referral_rewards_on_claim_id              (claim_id) UNIQUE
#  index_referral_rewards_on_contract_id           (contract_id)
#  index_referral_rewards_on_harvest_id            (harvest_id)
#  index_referral_rewards_on_referred_wallet_id    (referred_wallet_id)
#  index_referral_rewards_on_referrer_wallet_id    (referrer_wallet_id)
#  index_referral_rewards_on_reward_allocation_id  (reward_allocation_id)
#  index_referral_rewards_unique                   (referrer_wallet_id,harvest_id,referred_wallet_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (claim_id => claims.id)
#  fk_rails_...  (contract_id => contracts.id)
#  fk_rails_...  (harvest_id => harvests.id)
#  fk_rails_...  (referred_wallet_id => wallets.id)
#  fk_rails_...  (referrer_wallet_id => wallets.id)
#  fk_rails_...  (reward_allocation_id => reward_allocations.id)
#
class ReferralReward < ApplicationRecord
  belongs_to :referrer_wallet, class_name: "Wallet"
  belongs_to :referred_wallet, class_name: "Wallet"
  belongs_to :harvest, optional: true
  belongs_to :contract, optional: true
  belongs_to :claim, optional: true
  belongs_to :reward_allocation, optional: true

  validates :amount, presence: true

  scope :for_referrer, ->(wallet) { where(referrer_wallet: wallet) }
  scope :for_harvest, ->(harvest) { where(harvest:) }
  scope :unallocated, -> { where(reward_allocation_id: nil) }
  scope :allocated, -> { where.not(reward_allocation_id: nil) }

  def amount_int
    amount.to_i
  end

  def allocated?
    reward_allocation_id.present?
  end
end
