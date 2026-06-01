# frozen_string_literal: true

class PortfolioController < InertiaController
  def index
    set_page_meta(
      title: "Portfolio – #{site_config[:name]}",
      description: "Overview of your positions across all Ern vaults."
    )

    contracts = Contract.includes(:provider_allocation_snapshots).filter_map do |contract|
      address = Contract.safe_address(contract)
      next unless address

      ContractSerializer.render_as_hash(contract)
    end

    total_wbtc_earned = if current_wallet
                          v1_wei = HarvestWalletSnapshot
                            .for_wallet(current_wallet.address)
                            .joins(:harvest)
                            .where(harvests: { contract_version: 1 })
                            .sum("COALESCE(harvest_wallet_snapshots.user_rewards::numeric, 0)")
                          v2_wei = Claim
                            .for_wallet(current_wallet.address)
                            .sum("CAST(amount AS numeric)")
                          (v1_wei + v2_wei).to_f / 1e8
    else
                          0
    end
    wbtc_rate = exchange_rates&.dig("wBTC")
    usd_value = wbtc_rate ? total_wbtc_earned * wbtc_rate : 0

    render_with_translations "portfolio",
      props: {
        contracts:,
        lifetimeEarnings: {
          total_wbtc_earned:,
          usd_value:
        },
        txHistoryPageSize: Config.get_int("tx_history_page_size", default: 10)
      },
      translations: {
        page: translations_for("pages.portfolio"),
        components: {
          transaction_history: translations_for("components.transaction_history"),
          lifetime_earnings: translations_for("components.metrics.lifetime_earnings")
        }
      }
  end
end
