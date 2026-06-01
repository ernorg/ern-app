# frozen_string_literal: true

# Stores one data point per contract per week: the blended yield rate,
# counterparty asset price, and per-provider APY breakdown. These rows
# are the source of truth for TrailingApy::Calculator, which reads them
# to run the DCA simulation instead of re-fetching from external APIs.
#
# == Schema Information
#
# Table name: weekly_contract_snapshots
# Database name: primary
#
#  id                       :bigint           not null, primary key
#  blended_apy              :decimal(, )      not null
#  counterparty_asset_price :decimal(, )      not null
#  provider_allocations     :jsonb            not null
#  provider_apys            :jsonb            not null
#  week_start               :date             not null
#  created_at               :datetime         not null
#  updated_at               :datetime         not null
#  contract_id              :bigint           not null
#
# Indexes
#
#  idx_weekly_contract_snapshots_contract_week     (contract_id,week_start) UNIQUE
#  index_weekly_contract_snapshots_on_contract_id  (contract_id)
#
# Foreign Keys
#
#  fk_rails_...  (contract_id => contracts.id)
#
class WeeklyContractSnapshot < ApplicationRecord
  belongs_to :contract

  validates :week_start, presence: true, uniqueness: { scope: :contract_id }
  validates :blended_apy, presence: true
  validates :counterparty_asset_price, presence: true

  scope :chronological, -> { order(week_start: :asc) }

  def self.for_range(contract, from_date, to_date)
    where(contract:)
      .where(week_start: from_date.beginning_of_week(:monday)..to_date)
      .chronological
  end
end
