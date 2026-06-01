# frozen_string_literal: true

# Reads current provider allocations from a V2 vault on-chain and creates
# a ProviderAllocationSnapshot record.
#
# Used by:
#   - SnapshotProviderAllocationsSubscriber (on TargetsUpdated / Rebalanced events)
#   - provider_snapshots:sync_all rake task   (manual / initial seed)
class SyncProviderAllocationsService < ServiceBase
  def initialize(contract, effective_from: Time.current)
    @contract = contract
    @effective_from = effective_from
  end

  def call
    address = Contract.safe_address(@contract)
    return success(snapshot: nil) unless address

    client = EthTransactionClient.new(private_key: nil)
    providers = client.call_contract(address, "getProviders()")
    return success(snapshot: nil) if providers.blank?

    allocations = providers.filter_map do |provider_address|
      normalized_provider_address = Contract.normalize_address(provider_address)
      weight = client.call_contract(address, "targetAllocation(address)", provider_address)
      name = client.call_contract(provider_address, "name()")
      next if weight.nil?

      chain_label = (name || normalized_provider_address).to_s.strip
      canonical = TrailingApy::ChainProviderCanonicalMap.canonical_for(chain_label)
      {
        "provider" => canonical,
        "provider_label" => chain_label,
        "provider_address" => normalized_provider_address,
        "weight_bps" => weight.to_i
      }
    end

    return success(snapshot: nil) if allocations.empty?

    snapshot = ProviderAllocationSnapshot.find_or_create_by!(contract: @contract, effective_from: @effective_from) do |snap|
      snap.allocations = allocations
      snap.source = "on_chain"
    end
    success(snapshot:)
  rescue StandardError => e
    Rails.logger.error "[SyncProviderAllocationsService] #{e.message}"
    failure(error: e.message)
  end
end
