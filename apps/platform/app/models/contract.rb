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

class Contract < ApplicationRecord
  has_paper_trail ignore: %i[updated_at last_polled_at total_assets last_indexed_block]

  has_many :weekly_contract_snapshots, dependent: :destroy
  has_many :provider_allocation_snapshots, dependent: :destroy
  has_many :claims, dependent: :destroy
  has_many :harvests, dependent: :nullify
  has_many :vault_interests, dependent: :destroy

  before_validation :generate_slug, if: -> { slug.blank? && name.present? }
  before_validation :normalize_address

  validates :name, presence: true, uniqueness: true
  validates :address, uniqueness: { case_sensitive: false }, format: { with: /\A0x[a-f0-9]{40}\z/ }, allow_nil: true
  validates :slug, uniqueness: true, allow_nil: true
  validates :underlying_asset, presence: true, inclusion: { in: %w[USDC USDT] }
  validates :decimals, presence: true, numericality: { only_integer: true, greater_than: 0 }
  validates :contract_version, presence: true, inclusion: { in: [1, 2] }
  validates :counterparty_asset, presence: true
  validate :address_immutable, on: :update

  scope :active, -> { where(active: true) }
  scope :deployed, -> { where.not(address: nil) }
  scope :coming_soon, -> { active.where(address: nil) }
  scope :live, -> { active.deployed }

  UNDERLYING_ASSETS = %w[USDC USDT].freeze
  VERSIONS = [1, 2].freeze
  KNOWN_PROVIDERS = %w[aave spark hodl].freeze
  UNDERLYING_ADDRESS_ENV_BY_ASSET = {
    "USDC" => "VITE_USDC_ADDRESS",
    "USDT" => "VITE_USDT_ADDRESS"
  }.freeze

  def self.for_asset(asset)
    find_by(underlying_asset: asset.upcase, active: true)
  end

  def self.addresses
    active.where.not(address: nil).pluck(:address)
  end

  def self.find_by_address(address)
    normalized = normalize_address(address)
    return if normalized.blank?

    where("LOWER(address) = ?", normalized).first
  end

  # Returns total_assets as integer (for calculations)
  def total_assets_int
    total_assets.to_i
  end

  # Total assets normalized to a human-readable USD value (stablecoin 1:1 peg assumption).
  def total_assets_usd
    total_assets_int.to_d / (10**decimals)
  end

  # Live net APY blended across all active providers weighted by current allocations.
  def current_apy
    cached = cached_current_blended_apy
    return cached[:net_apy] if cached

    result = yield_blender_current_result(nil)
    return nil unless result.success?

    result.net_apy
  end

  # Same rows as {#provider_allocations}, each merged with "current_apy" (net % after yield fee).
  def provider_allocations_with_current_apy
    allocs = provider_allocations
    cached = cached_current_blended_apy

    if cached
      fee_pct = cached[:fee_pct]
      by_canonical = cached[:provider_apys].index_by { |p| p[:provider].to_s }
    else
      result = yield_blender_current_result(allocs)
      unless result.success?
        return allocs.map { |a| a.merge("current_apy" => nil) }
      end
      fee_pct = result.fee_pct
      by_canonical = result.provider_apys.index_by { |p| p[:provider].to_s }
    end

    allocs.map do |a|
      gross = by_canonical[a["provider"]]&.fetch(:gross_apy)
      net =
        if gross.nil?
          nil
        else
          (gross.to_f * (100 - fee_pct) / 100.0).round(4)
        end
      a.merge("current_apy" => net)
    end
  end

  TRAILING_APY_WINDOWS = [7, 30, 90].freeze
  TRAILING_APY_CACHE_TTL = 20.minutes

  # Average net APY over the last N days from weekly snapshots.
  # Applies the protocol fee deduction to match current_apy (net) values.
  # Returns a percentage value (e.g. 3.41 for 3.41%).
  # Cached for 20 minutes; pre-warmed every 10 minutes by ApyCacheWarmJob.
  def average_apy(days:)
    ApyCache.fetch(self.class.average_apy_cache_key(id, days), expires_in: TRAILING_APY_CACHE_TTL) do
      compute_average_apy(days:)
    end
  end

  def apy_7_days
    average_apy(days: 7)
  end

  def apy_30_days
    average_apy(days: 30)
  end

  def apy_90_days
    average_apy(days: 90)
  end

  def self.average_apy_cache_key(contract_id, days)
    "contract:#{contract_id}:average_apy:#{days}d"
  end

  def self.current_blended_apy_cache_key(contract_id)
    "contract:#{contract_id}:current_blended_apy"
  end

  def underlying_address
    env_value_for(UNDERLYING_ADDRESS_ENV_BY_ASSET)
  end

  def self.normalize_address(address)
    address&.downcase&.strip.presence
  end

  def self.safe_address(contract)
    contract.address
  end

  # Current provider allocations (effective now, excludes future-dated snapshots)
  def provider_allocations
    provider_allocations_at(Time.current)
  end

  # Provider allocations effective at a specific point in time.
  # When provider_allocation_snapshots are eager-loaded, filters in Ruby to avoid N+1.
  def provider_allocations_at(date)
    if provider_allocation_snapshots.loaded?
      snapshot = provider_allocation_snapshots
        .select { |s| s.effective_from <= date }
        .max_by(&:effective_from)
      snapshot&.allocations || ProviderAllocationSnapshot::DEFAULT_ALLOCATIONS
    else
      provider_allocation_snapshots.effective_at(date)&.allocations ||
        ProviderAllocationSnapshot::DEFAULT_ALLOCATIONS
    end
  end

  def coming_soon?
    active? && address.blank?
  end

  def v1?
    contract_version == 1
  end

  def v2?
    contract_version == 2
  end

  private

  def cached_current_blended_apy
    ApyCache.read(self.class.current_blended_apy_cache_key(id))
  end

  def compute_average_apy(days:)
    from = days.days.ago.to_date.beginning_of_week(:monday)
    snapshots = weekly_contract_snapshots.where(week_start: from..).chronological
    return nil if snapshots.empty?

    fee_pct = Config.get_int("yield_fee_percentage", default: 10)
    fee_multiplier = (100 - fee_pct).to_f / 100
    avg = snapshots.average(:blended_apy)
    (avg.to_f * fee_multiplier * 100).round(4)
  end

  def yield_blender_current_result(allocations = nil)
    cache_key = allocations.nil? ? :_nil : allocations.hash
    @yield_blender_current_results ||= {}
    @yield_blender_current_results[cache_key] ||= TrailingApy::YieldBlender.call(
      contract: self,
      asset: underlying_asset,
      current: true,
      allocations:
    )
  end

  def env_value_for(mapping)
    env_key = mapping[underlying_asset]
    return unless env_key

    raw_value = begin
      ENV.fetch(env_key)
    rescue KeyError
      raise RuntimeError,
            "Missing required underlying address ENV variable #{env_key} for #{underlying_asset}"
    end

    normalized = self.class.normalize_address(raw_value)
    return normalized if normalized

    raise RuntimeError,
          "Missing or invalid underlying address ENV value for #{env_key} "\
          "(normalized: #{normalized.inspect})"
  end

  def normalize_address
    self.address = self.class.normalize_address(address)
  end

  def address_immutable
    return unless will_save_change_to_address? && persisted?
    return if address_in_database.blank?

    errors.add(:address, "cannot be changed once created")
  end

  def generate_slug
    slug_name = name.to_s.gsub(/([a-z\d])([A-Z])/, '\1-\2')
    self.slug = "v#{contract_version}-#{slug_name}".parameterize
  end
end
