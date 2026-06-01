# frozen_string_literal: true

class InertiaController < ApplicationController
  include Translatable

  # Include MetaHelper for SEO meta tag generation
  helper MetaHelper

  # Share data with all Inertia responses
  # see https://inertia-rails.dev/guide/shared-data
  inertia_share explorer_url_base: -> { Config.get("explorer_url_base", default: "https://etherscan.io") }
  inertia_share chain_id: -> { Config.get("chain_id", default: "42161") }
  inertia_share turnstile_site_key: -> { ENV.fetch("TURNSTILE_SITE_KEY", nil) }
  inertia_share turnstile_enabled: -> { Config.get_bool("turnstile_enabled", default: false) }
  inertia_share ramp_swaps_enabled: -> { Config.get_bool("ramp_swaps_enabled", default: false) }
  inertia_share ramp_buy_enabled: -> { Config.get_bool("ramp_buy_enabled", default: true) }
  inertia_share ramp_sell_enabled: -> { Config.get_bool("ramp_sell_enabled", default: true) }
  inertia_share bridge_enabled: -> { Config.get_bool("bridge_enabled", default: true) }
  inertia_share exchange_rates: -> { exchange_rates }
  inertia_share frontend_v2: -> { Config.get_bool("frontend_v2", default: false) }
  inertia_share user_has_role: -> { current_user&.has_any_role? == true }
  inertia_share marketing_url: -> { ENV.fetch("MARKETING_URL", "https://ern.app") }

  private

  # Access site configuration
  def site_config
    Rails.application.config.site
  end

  # Set page-specific meta tags for SEO
  # @param title [String] The page title
  # @param description [String] The page description
  def set_page_meta(title:, description:)
    view_context.content_for :meta_tags, helpers.meta_tags(title:, description:)
  end
end
