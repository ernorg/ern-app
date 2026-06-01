# frozen_string_literal: true

class SwapsController < InertiaController
  before_action :require_swaps_enabled

  def index
    set_page_meta(
      title: "#{I18n.t("pages.swaps.meta_title")} – #{site_config[:name]}",
      description: I18n.t("pages.swaps.meta_description")
    )

    render_with_translations "swaps",
      props: {
        moonpay_api_key: ENV["MOONPAY_PUBLISHABLE_API_KEY"]
      },
      translations: {
        page: {
          swaps: translations_for("pages.swaps"),
          buy_sell: translations_for("pages.buy_sell"),
          bridge: translations_for("pages.bridge")
        }
      }
  end

  private

  def require_swaps_enabled
    head :not_found unless Config.get_bool("ramp_swaps_enabled", default: false)
  end
end
