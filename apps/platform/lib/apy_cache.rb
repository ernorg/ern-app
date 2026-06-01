# frozen_string_literal: true

# Thin wrapper around a dedicated ActiveSupport::Cache::Store for APY data.
# Configured in config/initializers/apy_cache.rb.
# Falls back to Rails.cache if the store hasn't been assigned yet.
module ApyCache
  mattr_accessor :store

  def self.resolve_store
    store || Rails.cache
  end

  def self.read(key)
    resolve_store.read(key)
  end

  def self.write(key, value, **options)
    resolve_store.write(key, value, **options)
  end

  def self.fetch(key, **options, &block)
    resolve_store.fetch(key, **options, &block)
  end
end
