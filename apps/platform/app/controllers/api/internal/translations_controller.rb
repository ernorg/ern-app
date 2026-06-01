# frozen_string_literal: true

# Internal, authenticated endpoint used by:
#   - apps/marketing (next-intl runtime message loader)
#   - apps/platform/lib/trigger translationsDriftCheck task
#
# Returns the flat key → value map for a locale. Payload shape is stable:
#   { data: { locale: "en", messages: { "some.key": "…", … } } }
#
# Auth: TOOLS_API_JOBS_SECRET Bearer token (same as the other api/internal
# endpoints).
#
# Caching: server-side via Rails.cache (busted by Translations::UpsertService
# and Translations::DeleteKeyService). HTTP-level caching is deliberately
# short and marked private so marketing's revalidateTag("i18n:<locale>")
# remains authoritative.
class Api::Internal::TranslationsController < Api::BaseController
  CACHE_TTL = 1.hour

  skip_before_action :verify_authenticity_token
  before_action :verify_jobs_secret!

  def show
    locale = params.require(:locale).to_s.strip.downcase
    locale = Locales::LOCALE_ALIASES[locale] || locale

    unless Locales::SUPPORTED_LOCALE_CODES.include?(locale)
      render json: { error: "Unsupported locale" }, status: :bad_request
      return
    end

    messages = Rails.cache.fetch(
      Translatable.translation_cache_key(locale),
      expires_in: CACHE_TTL,
      skip_nil: true
    ) do
      Translation.for_locale(locale).pluck(:key, :value).to_h.presence
    end || {}

    response.set_header("Cache-Control", "private, max-age=60, stale-while-revalidate=300")
    render json: { data: { locale:, messages: } }
  end

  private

  def verify_jobs_secret!
    secret = ENV.fetch("TOOLS_API_JOBS_SECRET", nil)
    token = request.headers["Authorization"]&.sub(/\ABearer\s+/i, "")

    if secret.blank?
      render json: { error: "Jobs secret not configured" }, status: :internal_server_error
      return
    end

    unless token.present? && ActiveSupport::SecurityUtils.secure_compare(token, secret)
      render json: { error: "Unauthorized" }, status: :unauthorized
    end
  end
end
