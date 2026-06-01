# frozen_string_literal: true

module Locales
  DEFAULT_LOCALE = "en"
  SUPPORTED_LOCALES = [
    { code: "ar", label: "العربية" },
    { code: "de", label: "Deutsch" },
    { code: "en", label: "English" },
    { code: "es", label: "Español" },
    { code: "fr", label: "Français" },
    { code: "it", label: "Italiano" },
    { code: "ja", label: "日本語" },
    { code: "ko", label: "한국어" },
    { code: "pl", label: "Polski" },
    { code: "pt-br", label: "Português (Brasil)" },
    { code: "pt-pt", label: "Português (Portugal)" },
    { code: "tr", label: "Türkçe" },
    { code: "zh", label: "中文" }
  ].freeze

  SUPPORTED_LOCALE_CODES = SUPPORTED_LOCALES.map { _1[:code] }.freeze
  NON_DEFAULT_LOCALE_CODES = SUPPORTED_LOCALE_CODES - [DEFAULT_LOCALE]

  RTL_LOCALES = %w[ar].to_set.freeze

  LOCALE_ALIASES = {
    "en" => "en", "es" => "es", "pt" => "pt-pt", "pt_pt" => "pt-pt",
    "pt-pt" => "pt-pt", "pt_br" => "pt-br", "pt-br" => "pt-br",
    "fr" => "fr", "de" => "de", "it" => "it", "ja" => "ja",
    "ko" => "ko", "zh" => "zh", "ar" => "ar",
    "pl" => "pl", "tr" => "tr"
  }.freeze
end
