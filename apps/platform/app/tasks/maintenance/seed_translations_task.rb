# frozen_string_literal: true

module Maintenance
  # Seeds the translations table from marketing message JSON files and
  # platform en.yml. Run once after initial migration, or whenever a
  # full resync from disk is needed.
  #
  # Marketing messages: db/json/marketing_en.json
  # Platform keys:      config/locales/en.yml (flattened with "platform." prefix)
  class SeedTranslationsTask < MaintenanceTasks::Task
    no_collection

    def process
      seed_marketing_messages
      seed_platform_keys
      invalidate_caches
    end

    private

    def seed_marketing_messages
      file = Rails.root.join("db/json/marketing_en.json")

      unless file.exist?
        log("db/json/marketing_en.json not found, skipping marketing messages")
        return
      end

      messages = JSON.parse(file.read)
      return log("marketing_en.json is empty") if messages.empty?

      records = messages.map do |key, value|
        { key:, locale: "en", value:, updated_by: "maintenance:seed_translations" }
      end

      Translation.upsert_all(records, unique_by: %i[key locale], update_only: %i[value updated_by])

      log("Marketing messages: #{records.size} English keys seeded")
    end

    def seed_platform_keys
      yaml_path = Rails.root.join("config/locales/en.yml")

      unless yaml_path.exist?
        log("en.yml not found, skipping platform keys")
        return
      end

      raw = YAML.safe_load(yaml_path.read) || {}
      en_hash = raw.fetch("en", {})
      flat = flatten_hash(en_hash).transform_keys { |k| "platform.#{k}" }

      if flat.empty?
        log("No platform keys found in en.yml")
        return
      end

      records = flat.map do |key, value|
        { key:, locale: "en", value: value.to_s, updated_by: "maintenance:seed_translations" }
      end

      Translation.upsert_all(records, unique_by: %i[key locale], update_only: %i[value updated_by])

      log("Platform keys: #{records.size} English keys seeded")
    end

    def invalidate_caches
      Locales::SUPPORTED_LOCALE_CODES.each do |locale|
        Rails.cache.delete(Translatable.translation_cache_key(locale))
      end

      events = Locales::SUPPORTED_LOCALE_CODES.map { |locale| { locale: } }
      InvalidationEvent.insert_all(events) if events.any?

      log("Translation caches invalidated and #{events.size} invalidation events enqueued")
    end

    def flatten_hash(hash, prefix = nil)
      hash.each_with_object({}) do |(k, v), result|
        full_key = prefix ? "#{prefix}.#{k}" : k.to_s
        if v.is_a?(Hash)
          result.merge!(flatten_hash(v, full_key))
        else
          result[full_key] = v
        end
      end
    end

    def log(message)
      Rails.logger.info("[SeedTranslationsTask] #{message}")
    end
  end
end
