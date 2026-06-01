# frozen_string_literal: true

module Translations
  class TranslateService < ServiceBase
    def initialize(messages:, source_locale: "en", target_locales: nil)
      @messages = messages
      @source_locale = source_locale
      @target_locales = target_locales
    end

    def call
      effective_targets = @target_locales || Locales::SUPPORTED_LOCALE_CODES.reject { _1 == @source_locale }

      result = TriggerDev::Client.new.trigger_task("translate-messages", {
        sourceLocale: @source_locale,
        targetLocales: effective_targets,
        messages: @messages
      })

      success(
        task_id: result.dig("id"),
        source_locale: @source_locale,
        target_locales: effective_targets,
        key_count: @messages.size
      )
    end
  end
end
