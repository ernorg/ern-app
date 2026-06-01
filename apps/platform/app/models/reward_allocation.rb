# frozen_string_literal: true

# == Schema Information
#
# Table name: reward_allocations
# Database name: primary
#
#  id                :bigint           not null, primary key
#  allocations_count :integer          not null
#  allocations_data  :jsonb
#  block_number      :bigint
#  confirmed_at      :datetime
#  error_message     :text
#  status            :string           default("pending"), not null
#  submitted_at      :datetime
#  total_amount      :string           not null
#  transaction_hash  :string
#  created_at        :datetime         not null
#  updated_at        :datetime         not null
#
# Indexes
#
#  index_reward_allocations_on_block_number      (block_number)
#  index_reward_allocations_on_status            (status)
#  index_reward_allocations_on_transaction_hash  (transaction_hash) UNIQUE WHERE (transaction_hash IS NOT NULL)
#
class RewardAllocation < ApplicationRecord
  has_many :referral_rewards, dependent: :nullify

  STATUSES = %w[pending submitted confirmed failed].freeze

  validates :status, presence: true, inclusion: { in: STATUSES }
  validates :total_amount, presence: true
  validates :allocations_count, presence: true, numericality: { greater_than: 0 }

  scope :pending, -> { where(status: "pending") }
  scope :submitted, -> { where(status: "submitted") }
  scope :confirmed, -> { where(status: "confirmed") }
  scope :failed, -> { where(status: "failed") }

  def mark_submitted!(tx_hash)
    update!(
      status: "submitted",
      transaction_hash: tx_hash,
      submitted_at: Time.current
    )
  end

  def mark_confirmed!
    update!(
      status: "confirmed",
      confirmed_at: Time.current
    )
  end

  def mark_failed!(error)
    update!(
      status: "failed",
      error_message: error
    )
  end

  def total_amount_int
    total_amount.to_i
  end
end
