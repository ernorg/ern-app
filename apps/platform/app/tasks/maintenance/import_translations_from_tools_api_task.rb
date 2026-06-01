# frozen_string_literal: true

module Maintenance
  # Imports translations from the old tools-api PostgreSQL database into
  # the platform translations table.
  #
  # Requires TOOLS_API_DATABASE_URL env var pointing to the source database.
  # Example: postgresql://user:pass@host:5432/railway
  #
  # This truncates the local translations table before importing to avoid
  # duplicate key conflicts. Invalidation events are NOT imported (they are
  # transient and the platform creates its own).
  class ImportTranslationsFromToolsApiTask < MaintenanceTasks::Task
    no_collection

    def process
      source_url = ENV.fetch("TOOLS_API_DATABASE_URL") do
        raise "TOOLS_API_DATABASE_URL is not set. Set it to the tools-api database connection string."
      end

      log("Connecting to source database...")
      source_rows = fetch_source_translations(source_url)
      log("Fetched #{source_rows.size} translation rows from source")

      if source_rows.empty?
        log("No translations found in source database, nothing to import")
        return
      end

      ActiveRecord::Base.transaction do
        log("Truncating local translations table...")
        ActiveRecord::Base.connection.execute("TRUNCATE translations RESTART IDENTITY")

        log("Inserting #{source_rows.size} translations...")
        source_rows.each_slice(1000) do |batch|
          records = batch.map do |row|
            {
              key: row["key"],
              locale: row["locale"],
              value: row["value"] || "",
              updated_by: row["updated_by"],
              updated_at: row["updated_at"] || Time.current
            }
          end

          Translation.insert_all!(records)
        end

        reset_sequence
      end

      invalidate_caches

      log("Import complete: #{source_rows.size} translations imported")
    end

    private

    def fetch_source_translations(url)
      require "pg"

      conn = PG.connect(url)
      result = conn.exec("SELECT key, locale, value, updated_by, updated_at FROM translations ORDER BY id")
      result.to_a
    ensure
      conn&.close
    end

    def reset_sequence
      max_id = Translation.maximum(:id) || 0
      ActiveRecord::Base.connection.execute(
        "SELECT setval('translations_id_seq', #{max_id.to_i}, true)"
      )
      log("Sequence reset to #{max_id}")
    end

    def invalidate_caches
      Locales::SUPPORTED_LOCALE_CODES.each do |locale|
        Rails.cache.delete(Translatable.translation_cache_key(locale))
      end
      log("Translation caches invalidated")
    end

    def log(message)
      Rails.logger.info("[ImportTranslationsFromToolsApi] #{message}")
    end
  end
end
