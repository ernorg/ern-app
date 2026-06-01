# frozen_string_literal: true

class VaultsController < InertiaController
  def index
    set_page_meta(
      title: "Vaults – #{site_config[:name]}",
      description: "Browse available vaults. Deposit stablecoins and earn Bitcoin."
    )

    contracts = Contract.active.deployed.includes(:provider_allocation_snapshots).filter_map do |contract|
      ContractSerializer.render_as_hash(contract)
    end

    coming_soon_contracts = Contract.coming_soon.map do |contract|
      ContractSerializer.render_as_hash(contract, view: :coming_soon)
    end

    render_with_translations "vaults",
      props: {
        contracts:,
        comingSoonContracts: coming_soon_contracts
      },
      translations: {
        page: translations_for("pages.vaults")
      }
  end

  def show
    contract = Contract.find_by!(slug: params[:slug])
    address = Contract.safe_address(contract)
    raise ActiveRecord::RecordNotFound unless address

    set_page_meta(
      title: "#{contract.name} – #{site_config[:name]}",
      description: "View vault details, deposit, withdraw, and track your earnings."
    )

    serialized = ContractSerializer.render_as_hash(contract, view: :detailed)

    last_harvest = Harvest.for_contract(address).recent.first
    total_distributed_wei = Harvest.for_contract(address).sum("CAST(reward_bought AS numeric) - CAST(fee_taken AS numeric)")

    interval_hours = Config.get("harvest_interval_hours")&.to_i || 6
    next_harvest_at = if contract.last_harvest_at
      contract.last_harvest_at + interval_hours.hours
    else
      Time.current
    end

    render_with_translations "vault-detail",
      props: {
        contract: serialized,
        lastHarvest: last_harvest ? {
          block_timestamp: last_harvest.block_timestamp&.iso8601,
          reward_bought: last_harvest.reward_bought,
          fee_taken: last_harvest.fee_taken,
          user_rewards: last_harvest.user_rewards.to_s
        } : nil,
        nextHarvestAt: next_harvest_at.iso8601,
        totalDistributed: total_distributed_wei.to_i.to_s,
        yieldFeePercentage: Config.get_int("yield_fee_percentage", default: 10),
        txHistoryPageSize: Config.get_int("tx_history_page_size", default: 10)
      },
      translations: {
        page: translations_for("pages.vault_detail"),
        components: {
          deposit_withdraw: translations_for("components.deposit_withdraw"),
          transaction_history: translations_for("components.transaction_history")
        },
        errors: translations_for("errors")
      }
  end
end
