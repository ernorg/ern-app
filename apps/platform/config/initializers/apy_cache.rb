# frozen_string_literal: true

# Dedicated cache store for APY data, separate from Rails.cache.
# Uses Redis when REDIS_URL is available (production / staging),
# falls back to in-process memory store otherwise (development).
Rails.application.config.after_initialize do
  ApyCache.store = if ENV["REDIS_URL"].present?
    ActiveSupport::Cache::RedisCacheStore.new(
      url: ENV["REDIS_URL"],
      namespace: "apy",
      expires_in: 20.minutes
    )
  else
    Rails.cache
  end
end
