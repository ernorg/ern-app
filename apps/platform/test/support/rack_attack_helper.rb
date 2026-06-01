# frozen_string_literal: true

module RackAttackHelper
  def with_isolated_rack_attack_cache
    original_store = Rack::Attack.cache.store
    Rack::Attack.cache.store = ActiveSupport::Cache::MemoryStore.new
    yield
  ensure
    Rack::Attack.cache.store = original_store
  end

  def within_fixed_rate_limit_window
    travel_to(Time.utc(2026, 1, 1, 12, 0, 0)) { yield }
  end

  # Temporarily replace a Rack::Attack throttle with a lower limit so tests
  # don't need to fire dozens of requests to hit the threshold.
  def with_throttle_limit(name, limit:)
    throttles = Rack::Attack.configuration.throttles
    original = throttles[name]
    raise ArgumentError, "Unknown throttle: #{name}" unless original

    throttles[name] = Rack::Attack::Throttle.new(
      name,
      { limit:, period: original.period },
      &original.block
    )
    yield
  ensure
    throttles[name] = original if original
  end
end
