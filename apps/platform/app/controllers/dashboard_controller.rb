# frozen_string_literal: true

class DashboardController < InertiaController
  def index
    if Config.get_bool("frontend_v2", default: false)
      locale_prefix = params[:locale] ? "/#{params[:locale]}" : ""
      return redirect_to "#{locale_prefix}/portfolio"
    end

    set_page_meta(
      title: "Dashboard – #{site_config[:name]}",
      description: "Manage your stablecoin deposits and track your Bitcoin yield earnings in real-time."
    )

    total_wbtc_earned = if current_wallet
                          v1_wei = HarvestWalletSnapshot
                            .for_wallet(current_wallet.address)
                            .joins(:harvest)
                            .where(harvests: { contract_version: 1 })
                            .sum("COALESCE(harvest_wallet_snapshots.user_rewards::numeric, 0)")
                          v2_wei = Claim
                            .for_wallet(current_wallet.address)
                            .sum("COALESCE(CAST(amount AS numeric), 0)")
                          (v1_wei + v2_wei).to_f / 1e8
    else
                          0
    end
    wbtc_rate = exchange_rates&.dig("wBTC")
    usd_value = wbtc_rate ? total_wbtc_earned * wbtc_rate : 0
    render_with_translations "dashboard",
      props: {
        lifetimeEarnings: {
          total_wbtc_earned:,
          usd_value:
        },
        yieldFeePercentage: Config.get_int("yield_fee_percentage", default: 10),
        txHistoryPageSize: Config.get_int("tx_history_page_size", default: 10)
      },
      translations: {
        page: translations_for("pages.dashboard"),
        components: {
          metrics: translations_for("components.metrics"),
          current_apy: translations_for("components.current_apy"),
          deposit_withdraw: translations_for("components.deposit_withdraw"),
          transaction_history: translations_for("components.transaction_history")
        },
        errors: translations_for("errors")
      }
  end
end
