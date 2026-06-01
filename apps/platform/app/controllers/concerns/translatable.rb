# frozen_string_literal: true

module Translatable
  extend ActiveSupport::Concern

  DEFAULT_LOCALE = Locales::DEFAULT_LOCALE
  SUPPORTED_LOCALES = Locales::SUPPORTED_LOCALES
  SUPPORTED_LOCALE_CODES = Locales::SUPPORTED_LOCALE_CODES
  NON_DEFAULT_LOCALE_CODES = Locales::NON_DEFAULT_LOCALE_CODES
  TRANSLATIONS_CACHE_TTL = 1.hour
  COMMON_TRANSLATION_SCOPES = {
    brand: "brand",
    navigation: "navigation",
    footer: "components.footer",
    welcome_overlay: "components.welcome_overlay"
  }.freeze

  def self.translation_cache_key(locale)
    "platform_translations_#{locale}"
  end

  included do
    before_action :set_locale
    helper_method :resolved_locale, :locale_prefix_for

    inertia_share current_locale: -> { resolved_locale }
    inertia_share available_locales: -> { SUPPORTED_LOCALES }
    inertia_share locale_switcher_enabled: -> { Config.get_bool("locale_switcher_enabled", default: false) }
    inertia_share translations: -> { common_translations }
  end

  module ClassMethods
    def translation_cache_key(locale)
      Translatable.translation_cache_key(locale)
    end

    def translations_for(scope)
      I18n.t(scope, default: {}).deep_symbolize_keys
    end
  end

  private

  def set_locale
    locale = resolved_locale.tr("-", "_").to_sym
    I18n.locale = I18n.available_locales.include?(locale) ? locale : I18n.default_locale
  end

  def resolved_locale
    @resolved_locale ||= begin
      raw = params[:locale].presence
      raw = raw.to_s.strip.downcase
      SUPPORTED_LOCALE_CODES.include?(raw) ? raw : DEFAULT_LOCALE
    end
  end

  def locale_prefix_for(locale = resolved_locale)
    normalized = locale.to_s.strip.downcase
    return "" if normalized.blank? || normalized == DEFAULT_LOCALE
    return "" unless NON_DEFAULT_LOCALE_CODES.include?(normalized)

    "/#{normalized}"
  end

  def common_translations
    COMMON_TRANSLATION_SCOPES.to_h { |key, scope| [key, translations_for(scope)] }
  end

  def fetch_remote_translations(locale)
    Rails.cache.fetch(self.class.translation_cache_key(locale), expires_in: TRANSLATIONS_CACHE_TTL, skip_nil: true) do
      Translation.for_locale(locale).pluck(:key, :value).to_h.presence
    end
  end

  def translations_for(scope)
    fallback = self.class.translations_for(scope)

    remote = remote_translations_for_resolved_locale
    return fallback unless remote.is_a?(Hash)

    translated = translated_scope_from_flat(remote, scope)
    return fallback if translated.blank?

    fallback.deep_merge(translated)
  end

  def translated_scope_from_flat(flat, scope)
    result = {}
    prefixes = ["platform.#{scope}.", "#{scope}."]

    flat.each do |full_key, value|
      next unless value.is_a?(String)

      matched_prefix = prefixes.find { full_key.start_with?(_1) }
      next if matched_prefix.nil?

      suffix = full_key.delete_prefix(matched_prefix)
      next if suffix.blank?

      set_nested_translation(result, suffix.split("."), value)
    end

    result.deep_symbolize_keys
  end

  def remote_translations_for_resolved_locale
    @remote_translations_for_resolved_locale ||= fetch_remote_translations(resolved_locale)
  end

  def set_nested_translation(target, path_segments, value)
    current = target

    path_segments[0...-1].each do |segment|
      current[segment] ||= {}
      current = current[segment]
    end

    current[path_segments.last] = value
  end

  def render_with_translations(component, props: {}, translations: {})
    symbolized_translations = translations.deep_symbolize_keys
    merged_translations = common_translations.deep_merge(symbolized_translations)
    render inertia: component, props: props.merge(translations: merged_translations)
  end
end
