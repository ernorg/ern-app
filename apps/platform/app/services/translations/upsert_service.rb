# frozen_string_literal: true

module Translations
  class UpsertService < ServiceBase
    SOURCE_LOCALE = "en"
    MAX_KEYS_PER_TRANSLATION_BATCH = 95

    def initialize(changes:, updated_by:, auto_translate: true, idempotency_prefix: nil)
      @changes = changes
      @updated_by = updated_by
      @auto_translate = auto_translate
      @idempotency_prefix = idempotency_prefix
    end

    def call
      deduped = {}
      @changes.each do |change|
        deduped["#{change[:locale]}\x00#{change[:key]}"] = change
      end

      upserts = deduped.values
      affected_locales = upserts.map { _1[:locale] }.uniq & Locales::SUPPORTED_LOCALE_CODES

      ApplicationRecord.transaction do
        upserts.each do |change|
          Translation.upsert(
            { key: change[:key], locale: change[:locale], value: change[:value], updated_by: @updated_by },
            unique_by: %i[key locale]
          )
        end

        affected_locales.each do |locale|
          InvalidationEvent.create!(locale:)
          Rails.cache.delete(Translatable.translation_cache_key(locale))
        end
      end

      translation_task_ids = []

      if @auto_translate
        source_changes = upserts.select { _1[:locale] == SOURCE_LOCALE }.sort_by { _1[:key] }

        if source_changes.any?
          client = TriggerDev::Client.new

          source_changes.each_slice(MAX_KEYS_PER_TRANSLATION_BATCH).each_with_index do |batch, index|
            messages = batch.to_h { [_1[:key], _1[:value]] }
            options = {}
            options[:idempotency_key] = "#{@idempotency_prefix}:#{index + 1}" if @idempotency_prefix.present?

            result = client.trigger_task("translate-messages", {
              sourceLocale: SOURCE_LOCALE,
              messages:
            }, **options)

            translation_task_ids << result.dig("id")
          end
        end
      end

      success(
        updated: upserts.size,
        locales: affected_locales,
        translation_task_id: translation_task_ids.first,
        translation_task_ids:
      )
    end
  end
end
