# frozen_string_literal: true

module TrailingApy
  # Blends weekly APY series from multiple yield providers according to
  # a contract's provider allocation history over time.
  #
  # For V1 contracts (single provider, static allocation), this is a passthrough.
  # For V2 contracts, it applies the correct allocation weights at each point in
  # the simulation timeline, respecting on-chain rebalance events.
  class YieldBlender < ServiceBase
    PROVIDER_CLASSES = {
      "aave" => TrailingApy::YieldProviders::Aave,
      "spark" => TrailingApy::YieldProviders::Spark,
      "hodl" => TrailingApy::YieldProviders::Hodl
    }.freeze

    # @param contract [Contract]
    # @param asset [String] underlying asset symbol (USDC, USDT)
    # @param from_date [Date, nil] omit together with to_date for live/current APY
    # @param to_date [Date, nil]
    # @param current [Boolean] when true, returns a single blended live APY instead of a weekly series
    # @param allocations [Array<Hash>, nil] pre-loaded provider allocations to avoid redundant queries
    def initialize(contract:, asset:, from_date: nil, to_date: nil, current: false, allocations: nil)
      @contract = contract
      @asset = asset
      @from_date = from_date
      @to_date = to_date
      @current = current
      @allocations = allocations
    end

    def call
      if !@current && (@from_date.blank? || @to_date.blank?)
        return failure(error: "from_date and to_date are required unless current is true")
      end

      @current ? call_current : call_historical
    end

    private

    # Returns live blended APY from each provider's real-time rate.
    # result.net_apy, result.gross_apy, result.provider_apys, result.fee_pct
    def call_current
      allocations = @allocations || @contract.provider_allocations

      provider_apys = allocations.map do |alloc|
        provider = resolve_provider(alloc["provider"])
        gross_apy = provider.current_apy(asset: @asset)
        row = { provider: alloc["provider"], gross_apy:, weight_bps: alloc["weight_bps"] }
        row[:provider_label] = alloc["provider_label"] if alloc["provider_label"].present?
        row
      end

      gross_blended = provider_apys.sum { |p| p[:gross_apy] * p[:weight_bps] / 10_000.0 }
      fee_pct = Config.get_int("yield_fee_percentage", default: 10)
      net_blended = gross_blended * (100 - fee_pct) / 100.0

      success(
        net_apy: net_blended.round(4),
        gross_apy: gross_blended.round(4),
        provider_apys:,
        fee_pct:
      )
    rescue StandardError => e
      failure(error: "Failed to compute current blended APY: #{e.message}")
    end

    # Returns blended weekly APY with per-provider breakdown.
    # result.weeks => [{ week_start:, apy:, provider_apys: [...], allocations: [...] }, ...]
    def call_historical
      allocation_timeline = build_allocation_timeline
      all_providers = allocation_timeline.flat_map { |a| a[:allocations].map { |pa| pa["provider"] } }.uniq
      provider_series = fetch_all_provider_series(all_providers)

      week_dates = weeks_between(@from_date, @to_date)

      weeks = week_dates.map do |week_start|
        allocations = effective_allocations_at(allocation_timeline, week_start)
        per_provider = allocations.map do |alloc|
          provider_name = alloc["provider"]
          provider_apy = find_provider_apy(provider_series[provider_name], week_start)
          row = { provider: provider_name, apy: provider_apy, weight_bps: alloc["weight_bps"] }
          row[:provider_label] = alloc["provider_label"] if alloc["provider_label"].present?
          row
        end
        blended_apy = per_provider.sum { |p| p[:apy] * BigDecimal(p[:weight_bps].to_s) / BigDecimal("10000") }
        { week_start:, apy: blended_apy, provider_apys: per_provider, allocations: }
      end

      success(weeks:)
    end

    def build_allocation_timeline
      snapshots = @contract.provider_allocation_snapshots
                           .where("effective_from <= ?", @to_date)
                           .order(effective_from: :asc)
                           .to_a

      if snapshots.empty?
        return [{ effective_from: @from_date.to_time, allocations: ProviderAllocationSnapshot::DEFAULT_ALLOCATIONS }]
      end

      # If the first snapshot is after from_date, prepend a default allocation
      timeline = []
      if snapshots.first.effective_from.to_date > @from_date
        timeline << { effective_from: @from_date.to_time, allocations: ProviderAllocationSnapshot::DEFAULT_ALLOCATIONS }
      end

      snapshots.each do |snap|
        timeline << { effective_from: snap.effective_from, allocations: snap.allocations }
      end

      timeline
    end

    def effective_allocations_at(timeline, date)
      applicable = timeline.select { |t| t[:effective_from].to_date <= date }
      (applicable.last || timeline.first)[:allocations]
    end

    def fetch_all_provider_series(provider_names)
      provider_names.each_with_object({}) do |name, hash|
        provider = resolve_provider(name)
        hash[name] = provider.weekly_apy_series(asset: @asset, from_date: @from_date, to_date: @to_date)
      end
    end

    def find_provider_apy(series, week_start)
      return BigDecimal("0") unless series

      entry = series.find { |s| s[:week_start] == week_start }
      entry ? entry[:apy] : BigDecimal("0")
    end

    def resolve_provider(name)
      canonical = TrailingApy::ChainProviderCanonicalMap.canonical_for(name)
      klass = PROVIDER_CLASSES[canonical]
      raise ArgumentError, "Unknown yield provider: #{name}" unless klass

      klass.new
    end

    def weeks_between(from_date, to_date)
      weeks = []
      current = from_date.beginning_of_week(:monday)
      while current <= to_date
        weeks << current
        current += 1.week
      end
      weeks
    end
  end
end
