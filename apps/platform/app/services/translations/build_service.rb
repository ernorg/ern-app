# frozen_string_literal: true

module Translations
  class BuildService < ServiceBase
    SOURCE_LOCALE = "en"

    def initialize(locale: nil)
      @locale = locale
    end

    def call
      if @locale
        messages = Translation.for_locale(@locale).pluck(:key, :value).to_h
        success(data: { locale: @locale, messages: })
      else
        rows = Translation.order(:locale, :key).pluck(:key, :locale, :value)
        files = build_locale_messages(rows)
        analysis = build_analysis(files)

        success(data: {
          sourceLocale: SOURCE_LOCALE,
          locales: locale_metadata,
          files:,
          analysis:
        })
      end
    end

    private

    def locale_metadata
      Locales::SUPPORTED_LOCALES.map do |loc|
        {
          code: loc[:code],
          name: loc[:name],
          isRtl: Locales::RTL_LOCALES.include?(loc[:code])
        }
      end
    end

    def build_locale_messages(rows)
      files = Locales::SUPPORTED_LOCALE_CODES.index_with { {} }
      seen_raw_locales = Hash.new { |h, k| h[k] = {} }

      rows.each do |key, locale, value|
        normalized = normalize_locale(locale)
        next unless normalized

        files[normalized] ||= {}

        if files[normalized].key?(key) && seen_raw_locales[normalized][key] != locale
          Rails.logger.warn(
            "[BuildService] Locale collision: key=#{key} has values from both " \
            "#{seen_raw_locales[normalized][key].inspect} and #{locale.inspect} (normalized to #{normalized})"
          )
        end

        seen_raw_locales[normalized][key] = locale
        files[normalized][key] = value
      end

      files
    end

    def build_analysis(files)
      source_keys = Set.new((files[SOURCE_LOCALE] || {}).keys)

      missing_keys_by_locale = Locales::SUPPORTED_LOCALE_CODES.index_with do |locale|
        locale_keys = Set.new((files[locale] || {}).keys)
        source_keys.reject { locale_keys.include?(_1) }
      end

      extra_keys_by_locale = Locales::SUPPORTED_LOCALE_CODES.index_with do |locale|
        (files[locale] || {}).keys.reject { source_keys.include?(_1) }
      end

      {
        totalKeys: source_keys.size,
        missingKeysByLocale: missing_keys_by_locale,
        extraKeysByLocale: extra_keys_by_locale
      }
    end

    def normalize_locale(locale)
      Locales::LOCALE_ALIASES[locale.strip.downcase.tr("-", "_")]
    end
  end
end
