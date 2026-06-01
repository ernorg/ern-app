# frozen_string_literal: true

# == Schema Information
#
# Table name: contracts
# Database name: primary
#
#  id                      :bigint           not null, primary key
#  active                  :boolean          default(TRUE), not null
#  address                 :string
#  contract_version        :integer          default(1), not null
#  counterparty_asset      :string           default("BTC"), not null
#  decimals                :integer          default(6), not null
#  deployment_progress     :jsonb
#  deprecated              :boolean          default(FALSE), not null
#  last_harvest_at         :datetime
#  last_harvest_attempt_at :datetime
#  last_indexed_block      :bigint           default(0), not null
#  last_polled_at          :datetime
#  name                    :string           not null
#  protocol_fee_bps        :integer
#  reward_duration         :integer
#  slug                    :string
#  start_block             :bigint           default(0), not null
#  total_assets            :string
#  underlying_asset        :string           not null
#  created_at              :datetime         not null
#  updated_at              :datetime         not null
#
# Indexes
#
#  index_contracts_on_active            (active)
#  index_contracts_on_lower_address     (lower((address)::text)) UNIQUE WHERE (address IS NOT NULL)
#  index_contracts_on_name              (name) UNIQUE
#  index_contracts_on_slug              (slug) UNIQUE
#  index_contracts_on_underlying_asset  (underlying_asset)
#
class ContractSerializer < Blueprinter::Base
  fields :slug, :name, :underlying_asset, :counterparty_asset,
         :total_assets, :decimals, :active, :deprecated,
         :total_assets_usd

  field :provider_allocations do |contract|
    contract.provider_allocations_with_current_apy
  end

  field :address do |contract|
    contract.address
  rescue RuntimeError
    nil
  end

  field :underlying_token_address do |contract|
    contract.underlying_address
  rescue RuntimeError
    nil
  end

  field :version do |contract|
    contract.contract_version
  end

  field :current_apy do |contract, options|
    if options[:current_apy_by_contract]
      options[:current_apy_by_contract][contract.id]
    else
      contract.current_apy
    end
  end

  field :apy_7_days do |contract|
    contract.apy_7_days
  end

  field :apy_30_days do |contract|
    contract.apy_30_days
  end

  field :apy_90_days do |contract|
    contract.apy_90_days
  end

  view :coming_soon do
    excludes :total_assets, :total_assets_usd, :address,
             :underlying_token_address,
             :current_apy, :apy_7_days, :apy_30_days, :apy_90_days
  end

  view :detailed do
    association :allocation_history, blueprint: ProviderAllocationSnapshotSerializer do |contract|
      contract.provider_allocation_snapshots.chronological
    end
  end
end
