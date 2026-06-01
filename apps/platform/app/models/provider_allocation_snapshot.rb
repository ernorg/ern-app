# frozen_string_literal: true

# Tracks provider allocation changes over time for a contract.
# Each record represents a point-in-time allocation state, effective from
# a given timestamp. For V1 contracts there's a single static record
# (100% Aave). V2 contracts get new records when TargetsUpdated events
# are indexed from on-chain rebalances.
#
# allocations format: [{"provider" => canonical slug, "provider_label" => on-chain name() or address,
#   "provider_address" => "0x...", "weight_bps" => 6000}, ...]. provider_label/provider_address are optional
#   for legacy rows; provider is canonical for YieldBlender.
# source: "manual" (seed/admin), "on_chain" (indexed from TargetsUpdated event)
# == Schema Information
#
# Table name: provider_allocation_snapshots
# Database name: primary
#
#  id             :bigint           not null, primary key
#  allocations    :jsonb            not null
#  effective_from :datetime         not null
#  source         :string           default("manual"), not null
#  created_at     :datetime         not null
#  updated_at     :datetime         not null
#  contract_id    :bigint           not null
#
# Indexes
#
#  idx_provider_alloc_contract_effective  (contract_id,effective_from) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (contract_id => contracts.id)
#
class ProviderAllocationSnapshot < ApplicationRecord
  # Used when no snapshot is effective yet (e.g. before first on-chain TargetsUpdated / seed row).
  DEFAULT_ALLOCATIONS = [{ "provider" => "aave", "weight_bps" => 10_000 }].freeze

  belongs_to :contract

  validates :allocations, presence: true
  validates :effective_from, presence: true
  validates :source, presence: true
  validate :validate_allocations_format

  scope :chronological, -> { order(effective_from: :asc) }

  # Returns the allocation that was active at a given point in time.
  def self.effective_at(date)
    where("effective_from <= ?", date).order(effective_from: :desc).first
  end

  # Returns all allocation changes within a date range, ordered chronologically.
  def self.within(from_date, to_date)
    where("effective_from >= ? AND effective_from <= ?", from_date, to_date)
      .chronological
  end

  private

  def validate_allocations_format
    return if allocations.blank?

    unless allocations.is_a?(Array) && allocations.all? { |a| a.is_a?(Hash) && a["provider"].present? && a["weight_bps"].present? }
      errors.add(:allocations, "must be an array of {provider, weight_bps} hashes (optional provider_label/provider_address)")
      return
    end

    total = allocations.sum { |a| a["weight_bps"].to_i }
    errors.add(:allocations, "weights must sum to 10000 bps, got #{total}") unless total == 10_000
  end
end
