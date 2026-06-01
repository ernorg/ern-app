# frozen_string_literal: true

module Translations
  class DeleteKeyService < ServiceBase
    def initialize(key:)
      @key = key
    end

    def call
      deleted_count = 0

      ApplicationRecord.transaction do
        deleted_count = Translation.where(key: @key).delete_all

        if deleted_count > 0
          Locales::SUPPORTED_LOCALE_CODES.each do |locale|
            InvalidationEvent.create!(locale:)
            Rails.cache.delete(Translatable.translation_cache_key(locale))
          end
        end
      end

      if deleted_count == 0
        failure(error: "Translation key \"#{@key}\" not found")
      else
        success(key: @key, deleted: deleted_count, locales: Locales::SUPPORTED_LOCALE_CODES)
      end
    end
  end
end
