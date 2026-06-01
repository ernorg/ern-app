# frozen_string_literal: true

module Admin
  class BaseController < InertiaController
    include Authenticatable
    include Paginatable

    rescue_from ActionController::InvalidAuthenticityToken do
      render json: { error: "Invalid CSRF token", code: "invalid_csrf_token" }, status: :forbidden
    end

    # Admin routes are always served in English — no locale picker, no remote fetch.
    inertia_share admin: -> { current_user&.admin_role? == true }
    inertia_share current_user: -> { current_user&.as_json(only: %i[id email name avatar_url]) }
    inertia_share current_locale: -> { "en" }
    inertia_share available_locales: -> { [] }
    inertia_share translations: -> { admin_translations }
    inertia_share is_production: -> { ENV["APP_REAL_ENV"]&.downcase == "production" }

    private

    def admin_translations
      locale_file = Rails.root.join("config/locales/en.admin.yml")
      yaml = YAML.load_file(locale_file) || {}

      yaml.fetch("en", {}).deep_symbolize_keys
    end
  end
end
