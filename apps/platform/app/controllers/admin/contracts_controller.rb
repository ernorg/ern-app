# frozen_string_literal: true

require "open3"
require "json"
require "eth"

class Admin::ContractsController < Admin::BaseController
  before_action :set_paper_trail_whodunnit

  def index
    contracts = Contract.order(active: :desc, name: :asc)

    addresses = contracts.filter_map(&:address)
    events_counts = ContractEvent.where(contract_address: addresses).group(:contract_address).count
    harvests_counts = Harvest.where(contract_address: addresses).group(:contract_address).count

    contracts_with_stats = contracts.map do |contract|
      {
        **contract.as_json(
          only: [ :id, :name, :underlying_asset, :decimals, :active, :deprecated, :start_block, :total_assets, :last_harvest_at, :last_indexed_block, :created_at, :updated_at ],
          methods: [ :address, :underlying_address ]
        ),
        events_count: events_counts[contract.address] || 0,
        harvests_count: harvests_counts[contract.address] || 0
      }
    end

    render inertia: "admin/contracts", props: {
      contracts: contracts_with_stats,
      can_create_contract: policy([:admin, :contract]).create?
    }
  end

  def show
    contract = Contract.find(params[:id])

    # Recent events for this contract
    recent_events = ContractEvent
      .where(contract_address: contract.address)
      .order(block_number: :desc, log_index: :desc)
      .limit(10)

    # Recent harvests for this contract
    recent_harvests = Harvest
      .where(contract_address: contract.address)
      .order(block_number: :desc)
      .limit(5)

    render inertia: "admin/contract", props: {
      contract: contract.as_json(
        only: [ :id, :name, :underlying_asset, :decimals, :active, :start_block, :total_assets, :last_harvest_at, :last_indexed_block, :created_at, :updated_at ],
        methods: [ :address, :underlying_address ]
      ),
      recent_events: recent_events.as_json(only: [ :id, :event_name, :args, :transaction_hash, :block_number, :block_timestamp ]),
      recent_harvests: recent_harvests.as_json(only: [ :id, :transaction_hash, :block_number, :block_timestamp, :underlying_yield, :reward_bought, :fee_taken, :total_supply, :created_at ]),
      underlying_assets: Contract::UNDERLYING_ASSETS
    }
  end

  def new
    deployment_artifacts, deployment_artifacts_error = load_v2_deployment_artifacts
    draft_contract = params[:contract_id].present? ? Contract.find_by(id: params[:contract_id]) : nil

    if draft_contract&.address.present?
      redirect_to admin_contract_path(draft_contract), alert: "This contract has already been deployed."
      return
    end

    render inertia: "admin/contract-new", props: {
      contract: contract_wizard_payload(draft_contract),
      underlying_assets: Contract::UNDERLYING_ASSETS,
      deployment_artifacts: deployment_artifacts,
      deployment_artifacts_error: deployment_artifacts_error,
      default_harvester_address: default_harvester_address,
      default_swap_router_address: default_swap_router_address,
      default_governance_timelock_address: default_governance_timelock_address
    }
  end

  def create
    deployment = verify_deployment!(create_contract_params)
    contract = Contract.new(
      name: create_contract_params[:name],
      address: create_contract_params[:address],
      underlying_asset: create_contract_params[:underlying_asset],
      decimals: create_contract_params[:decimals],
      start_block: create_contract_params[:start_block].presence || deployment[:block_number],
      contract_version: 2,
      counterparty_asset: create_contract_params[:counterparty_asset].presence || "BTC",
      active: false
    )

    if contract.save
      redirect_to admin_contract_path(contract), notice: "Contract deployed and created. Activate it manually when ready."
    else
      redirect_to new_admin_contract_path, alert: contract.errors.full_messages.join(", ")
    end
  rescue StandardError => e
    redirect_to new_admin_contract_path, alert: e.message
  end

  def create_draft
    attrs = create_draft_params
    existing_draft_id = attrs[:id]
    contract =
      if existing_draft_id.present?
        found = Contract.find(existing_draft_id)
        if found.address.present?
          render json: { error: "Cannot edit parameters for a deployed contract draft" }, status: :unprocessable_entity
          return
        end
        found
      else
        Contract.new(
          name: attrs[:name].presence || draft_name_for(attrs[:underlying_asset]),
          start_block: 0,
          contract_version: 2,
          active: false
        )
      end

    update_attrs = {
      underlying_asset: attrs[:underlying_asset],
      counterparty_asset: attrs[:counterparty_asset].presence || "BTC",
      decimals: attrs[:decimals].presence || 6,
      reward_duration: attrs[:reward_duration],
      protocol_fee_bps: attrs[:protocol_fee_bps]
    }
    update_attrs[:name] = attrs[:name] if attrs[:name].present?

    if contract.update(update_attrs)
      status = existing_draft_id.present? ? :ok : :created
      render json: { contract_id: contract.id }, status: status
    else
      render json: { error: contract.errors.full_messages.join(", ") }, status: :unprocessable_entity
    end
  end

  def save_draft_providers
    contract = Contract.find(params[:id])
    if contract.address.present?
      render json: { error: "Cannot edit providers for a deployed contract" }, status: :unprocessable_entity
      return
    end

    providers = draft_providers_params.fetch(:providers)
    allocations = providers.map do |provider|
      provider_address = provider[:address].to_s.downcase.strip
      provider_type = provider[:provider_type].to_s
      {
        "provider" => provider_type.presence || provider_address,
        "provider_label" => provider_address.presence || provider_type,
        "provider_address" => provider_address,
        "provider_type" => provider_type,
        "protocol_address" => provider[:protocol_address].to_s.downcase.strip,
        "weight_bps" => provider.fetch(:allocation_bps).to_i
      }
    end

    snapshot = contract.provider_allocation_snapshots.new(
      allocations: allocations,
      effective_from: Time.current,
      source: "manual"
    )

    if snapshot.save
      render json: { ok: true }, status: :ok
    else
      render json: { error: snapshot.errors.full_messages.join(", ") }, status: :unprocessable_entity
    end
  end

  def save_draft_parameters
    contract = Contract.find(params[:id])
    if contract.address.present?
      render json: { error: "Cannot edit parameters for a deployed contract" }, status: :unprocessable_entity
      return
    end

    attrs = save_draft_parameters_params

    update_attrs = {
      underlying_asset: attrs[:underlying_asset],
      counterparty_asset: attrs[:counterparty_asset].presence || "BTC",
      decimals: attrs[:decimals],
      reward_duration: attrs[:reward_duration],
      protocol_fee_bps: attrs[:protocol_fee_bps]
    }
    update_attrs[:name] = attrs[:name] if attrs[:name].present?

    if contract.update(update_attrs)
      render json: { ok: true }, status: :ok
    else
      render json: { error: contract.errors.full_messages.join(", ") }, status: :unprocessable_entity
    end
  end

  def save_deployment_progress
    contract = Contract.find(params[:id])
    if contract.address.present?
      render json: { error: "Cannot update deployment progress for a deployed contract" }, status: :unprocessable_entity
      return
    end

    raw = params[:deployment_progress]
    progress = case raw
    when ActionController::Parameters then raw.to_unsafe_h
    when Hash then raw
    end
    progress = nil if progress.blank?
    contract.update_column(:deployment_progress, progress)
    render json: { ok: true }, status: :ok
  rescue StandardError => e
    Rails.logger.error("[save_deployment_progress] Failed for contract=#{params[:id]}: #{e.class} #{e.message}")
    render json: { error: e.message }, status: :unprocessable_entity
  end

  def finalize_deployment
    contract = Contract.find(params[:id])
    if contract.address.present?
      render json: { error: "This contract has already been deployed" }, status: :unprocessable_entity
      return
    end

    attrs = finalize_deployment_params
    deployment = verify_deployment!(attrs)

    if contract.update(
      address: attrs[:address],
      start_block: attrs[:start_block].presence || deployment[:block_number],
      active: false,
      deployment_progress: nil
    )
      sync_warning = sync_provider_allocations_for(contract)
      payload = { ok: true, contract_id: contract.id }
      payload[:warning] = sync_warning if sync_warning.present?
      render json: payload, status: :ok
    else
      render json: { error: contract.errors.full_messages.join(", ") }, status: :unprocessable_entity
    end
  rescue StandardError => e
    render json: { error: e.message }, status: :unprocessable_entity
  end

  def update
    contract = Contract.find(params[:id])

    if contract.update(contract_params)
      redirect_to admin_contract_path(contract), notice: "Contract updated successfully"
    else
      redirect_to admin_contract_path(contract), alert: contract.errors.full_messages.join(", ")
    end
  end

  def activate
    contract = Contract.find(params[:id])

    notice = if contract.address.blank?
      "Contract activated as Coming Soon (no deployed address)"
    else
      "Contract activated successfully"
    end

    if contract.update(active: true)
      redirect_to admin_contract_path(contract), notice:
    else
      redirect_to admin_contract_path(contract), alert: contract.errors.full_messages.join(", ")
    end
  end

  def deactivate
    contract = Contract.find(params[:id])

    if contract.update(active: false)
      redirect_to admin_contract_path(contract), notice: "Contract deactivated successfully"
    else
      redirect_to admin_contract_path(contract), alert: contract.errors.full_messages.join(", ")
    end
  end

  def toggle_deprecated
    contract = Contract.find(params[:id])
    new_value = !contract.deprecated

    if contract.update(deprecated: new_value)
      notice = new_value ? "Contract marked as deprecated" : "Contract unmarked as deprecated"
      respond_to do |format|
        format.html { redirect_to "/admin/contracts", notice: }
        format.json { render json: { message: notice } }
      end
    else
      respond_to do |format|
        format.html { redirect_to "/admin/contracts", alert: contract.errors.full_messages.join(", ") }
        format.json { render json: { error: contract.errors.full_messages.join(", ") }, status: :unprocessable_entity }
      end
    end
  end

  def destroy
    contract = Contract.find(params[:id])

    # Prevent deletion if there are events or harvests
    if ContractEvent.where(contract_address: contract.address).exists?
      redirect_to admin_contract_path(contract), alert: "Cannot delete contract with existing events"
      return
    end

    contract.destroy!
    redirect_to "/admin/contracts", notice: "Contract deleted successfully"
  end

  def manage
    contract = Contract.find(params[:id])

    render inertia: "admin/contract-manage", props: {
      contract: contract.as_json(
        only: [:id, :name, :contract_version, :underlying_asset, :counterparty_asset, :decimals],
        methods: [:address, :underlying_address]
      ),
      chain_id: Config.get_int("chain_id", default: 1),
      asset_managers: asset_managers_for(contract)
    }
  end

  def poll
    contract = Contract.find(params[:id])

    if params[:sync].present?
      ContractEventPollerJob.perform_now(contract)
      message = "Event poller completed for #{contract.name}"
    else
      ContractEventPollerJob.perform_later(contract)
      message = "Event poller triggered for #{contract.name}"
    end

    respond_to do |format|
      format.html { redirect_to "/admin/contracts", notice: message }
      format.json { render json: { message: } }
    end
  end

  def harvest
    contract = Contract.find(params[:id])

    unless contract.active? && contract.address.present?
      message = "Cannot harvest: contract is not active or has no address"
      respond_to do |format|
        format.html { redirect_to "/admin/contracts", alert: message }
        format.json { render json: { message: }, status: :unprocessable_entity }
      end
      return
    end

    if contract.v2?
      HarvestV2Job.perform_later(contract)
    else
      HarvestJob.perform_later(contract)
    end

    message = "Harvest job triggered for #{contract.name}"
    respond_to do |format|
      format.html { redirect_to "/admin/contracts", notice: message }
      format.json { render json: { message: } }
    end
  end

  # WARNING: This action runs synchronously and destroys *all* harvests and events.
  # This is highly destructive and should NOT be used on production or large datasets.
  # Intended for resets/testing only; running on a large DB may lock or block the database.
  def destroy_harvests_and_events
    Maintenance::DestroyHarvestsAndEventsTask.new.process
    message = "All harvests and events destroyed successfully"

    respond_to do |format|
      format.html { redirect_to "/admin/contracts", notice: message }
      format.json { render json: { message: } }
    end
  end

  private

  ASSET_MANAGER_ROLE_HASH = "0xb1fadd3142ab2ad7f1337ea4d97112bcc8337fc11ce5b20cb04ad038adf99819"

  def asset_managers_for(contract)
    return [] if contract.address.blank?

    events = ContractEvent
      .where(contract_address: contract.address.downcase, event_name: [ContractEvent::ROLE_GRANTED, ContractEvent::ROLE_REVOKED])
      .where("args->>'role' = ?", ASSET_MANAGER_ROLE_HASH)
      .order(:block_number, :log_index)

    holders = Set.new
    events.each do |e|
      account = e.args["account"]&.downcase
      next unless account

      if e.event_name == ContractEvent::ROLE_GRANTED
        holders.add(account)
      else
        holders.delete(account)
      end
    end
    holders.to_a
  end

  def contract_params
    params.require(:contract).permit(:name, :underlying_asset, :decimals, :active, :start_block, :last_indexed_block)
  end

  def create_contract_params
    params.require(:contract).permit(
      :name,
      :address,
      :underlying_asset,
      :decimals,
      :start_block,
      :counterparty_asset,
      :deployment_tx_hash,
      :deployed_by
    )
  end

  def create_draft_params
    params.require(:contract).permit(
      :id,
      :name,
      :underlying_asset,
      :counterparty_asset,
      :decimals,
      :reward_duration,
      :protocol_fee_bps
    )
  end

  def save_draft_parameters_params
    params.require(:contract).permit(
      :name,
      :underlying_asset,
      :counterparty_asset,
      :decimals,
      :reward_duration,
      :protocol_fee_bps
    )
  end

  def draft_providers_params
    params.permit(providers: [ :address, :allocation_bps, :provider_type, :protocol_address ])
  end

  def finalize_deployment_params
    params.require(:contract).permit(
      :address,
      :start_block,
      :deployment_tx_hash,
      :deployed_by
    )
  end

  def verify_deployment!(attrs)
    tx_hash = attrs[:deployment_tx_hash].to_s.downcase.strip
    address = Contract.normalize_address(attrs[:address])
    deployed_by = attrs[:deployed_by].to_s.downcase.strip

    raise "Deployment transaction hash is required" if tx_hash.blank?
    raise "Deployer wallet address is required" if deployed_by.blank?

    rpc = EthRpcClient.new
    tx = rpc.call("eth_getTransactionByHash", [tx_hash])["result"]
    raise "Deployment transaction not found on chain" if tx.blank?

    from_address = tx["from"].to_s.downcase
    raise "Deployment transaction sender does not match connected wallet" unless from_address == deployed_by
    raise "Deployment transaction must create a contract" if tx["to"].present?

    receipt = rpc.call("eth_getTransactionReceipt", [tx_hash])["result"]
    raise "Deployment transaction is not mined yet" if receipt.blank?
    raise "Deployment transaction failed" unless receipt["status"].to_i(16) == 1

    deployed_address = Contract.normalize_address(receipt["contractAddress"])
    raise "Deployment receipt does not include a contract address" if deployed_address.blank?
    raise "Deployment receipt address does not match contract address" unless deployed_address == address

    { block_number: receipt["blockNumber"].to_i(16) }
  end

  def set_paper_trail_whodunnit
    PaperTrail.request.whodunnit = current_user&.email
  end

  def load_v2_deployment_artifacts
    artifacts = Rails.cache.fetch("admin/contracts/v2_deployment_artifacts_v6", expires_in: 6.hours, skip_nil: true) do
      contracts_dir = Rails.root.join("contracts/v2")

      core_sources = {
        ern_vault_v2: "src/ErnVaultV2.sol:ErnVaultV2",
        erc1967_proxy: "ERC1967Proxy",
        vault_rebalance_lib: "src/libs/VaultRebalanceLib.sol:VaultRebalanceLib",
        vault_emergency_lib: "src/libs/VaultEmergencyLib.sol:VaultEmergencyLib"
      }

      provider_sources = {
        hodl_provider: "src/providers/HodlProvider.sol:HodlProvider",
        aave_v3_provider: "src/providers/AaveV3Provider.sol:AaveV3Provider",
        spark_provider: "src/providers/SparkProvider.sol:SparkProvider",
        morpho_v2_provider: "src/providers/MorphoV2Provider.sol:MorphoV2Provider",
        mock_provider: "test/mocks/MockProvider.sol:MockProvider"
      }

      bytecodes = core_sources.to_h do |key, source|
        [ key, forge_bytecode(contracts_dir:, source:) ]
      end

      missing_core = core_sources.keys.select { |k| bytecodes[k].blank? }
      return nil if missing_core.any?

      provider_sources.each do |key, source|
        bytecodes[key] = forge_bytecode(contracts_dir:, source:)
      rescue StandardError => e
        Rails.logger.warn("Optional provider bytecode unavailable for #{key}: #{e.message}")
        bytecodes[key] = nil
      end

      link_references = extract_link_references(
        contracts_dir.join("out/ErnVaultV2.sol/ErnVaultV2.json")
      )

      bytecodes.merge(link_references:)
    end
    [ artifacts, nil ]
  rescue StandardError => e
    Rails.logger.error("Failed to load V2 deployment artifacts: #{e.message}")
    [ nil, e.message.to_s ]
  end

  def extract_link_references(json_path)
    return [] unless json_path.exist?

    parsed = JSON.parse(json_path.read)
    refs = parsed.dig("bytecode", "linkReferences") || {}

    refs.flat_map do |source_file, libs|
      libs.map do |lib_name, offsets|
        {
          source: source_file,
          name: lib_name,
          offsets: offsets.map { |o| o["start"] }
        }
      end
    end
  rescue JSON::ParserError => e
    Rails.logger.error("Failed to parse link references from #{json_path}: #{e.message}")
    []
  end

  def forge_bytecode(contracts_dir:, source:)
    forge_bin = resolve_forge_bin
    stdout = stderr = nil
    status = nil

    if forge_bin.present?
      stdout, stderr, status = Open3.capture3(
        forge_bin,
        "inspect",
        source,
        "bytecode",
        chdir: contracts_dir.to_s
      )
      bytecode = normalize_hex_bytecode(stdout.to_s)
      return bytecode if bytecode.present?
    end

    if source.include?(":")
      file_part, contract_name = source.split(":", 2)
      sol_file = File.basename(file_part)
    else
      contract_name = source
      sol_file = "#{source}.sol"
    end
    fallback = out_file_bytecode(contracts_dir:, relative_path: "out/#{sol_file}/#{contract_name}.json")
    return fallback if fallback.present?

    return nil if forge_bin.blank?

    error_message = stderr.to_s.strip
    error_message = stdout.to_s.strip if error_message.blank?
    error_message = "forge inspect #{source} failed (exit=#{status&.exitstatus})" if error_message.blank?
    raise "Failed to load bytecode for #{source}: #{error_message}"
  end

  def out_file_bytecode(contracts_dir:, relative_path:)
    path = contracts_dir.join(relative_path)
    return nil unless path.exist?

    parsed = JSON.parse(path.read)
    object =
      parsed.dig("bytecode", "object") ||
      parsed["bytecode"] ||
      parsed.dig("deployedBytecode", "object")
    normalize_hex_bytecode(object.to_s)
  rescue JSON::ParserError => e
    Rails.logger.error("Failed to parse bytecode JSON #{path}: #{e.message}")
    nil
  end

  def normalize_hex_bytecode(raw)
    normalized = raw.to_s.strip
    return nil if normalized.blank?

    # Bytecode may contain library placeholders like __$abcdef...$__ which
    # are valid and must be preserved for client-side linking.
    if normalized.match?(/\A0x[0-9a-fA-F_$]+\z/)
      return normalized.downcase
    end

    match = normalized.match(/0x[0-9a-fA-F_$]+/)
    return nil unless match

    match[0].downcase
  end

  def resolve_forge_bin
    return @_forge_bin if defined?(@_forge_bin)

    @_forge_bin =
      if (explicit = ENV.fetch("FORGE_BIN", "").to_s.strip).present?
        explicit
      elsif File.exist?(File.expand_path("~/.foundry/bin/forge"))
        File.expand_path("~/.foundry/bin/forge")
      elsif system("which forge >/dev/null 2>&1")
        "forge"
      end
  end

  def default_harvester_address
    private_key = ENV.fetch("HARVESTER_PRIVATE_KEY", "").to_s.strip.delete_prefix("0x")
    return nil if private_key.blank?
    return nil unless private_key.match?(/\A\h{64}\z/)

    Eth::Key.new(priv: private_key).address.to_s.downcase
  rescue StandardError => e
    Rails.logger.error("Failed to derive harvester address from HARVESTER_PRIVATE_KEY: #{e.message}")
    nil
  end

  def default_swap_router_address
    normalized_address_from_env("V2_SWAP_ROUTER_ADDRESS")
  end

  def default_governance_timelock_address
    normalized_address_from_env("V2_GOVERNANCE_TIMELOCK_ADDRESS")
  end

  def normalized_address_from_env(key)
    value = ENV.fetch(key, "").to_s.strip
    return nil if value.blank?

    Contract.normalize_address(value)
  rescue StandardError => e
    Rails.logger.error("Failed to normalize #{key}: #{e.message}")
    nil
  end

  def draft_name_for(asset)
    timestamp = Time.current.utc.strftime("%Y%m%d%H%M%S")
    "draft-v2-#{asset.to_s.downcase}-#{timestamp}-#{SecureRandom.hex(3)}"
  end

  def contract_wizard_payload(contract)
    if contract
      {
        id: contract.id,
        name: contract.name,
        address: contract.address.to_s,
        underlying_asset: contract.underlying_asset,
        counterparty_asset: contract.counterparty_asset,
        decimals: contract.decimals,
        start_block: contract.start_block,
        active: contract.active,
        reward_duration: contract.reward_duration,
        protocol_fee_bps: contract.protocol_fee_bps,
        provider_allocations: latest_draft_provider_allocations_for(contract),
        deployment_progress: contract.deployment_progress
      }
    else
      {
        id: nil,
        name: "",
        address: "",
        underlying_asset: "USDC",
        counterparty_asset: "BTC",
        decimals: 6,
        start_block: 0,
        active: false,
        reward_duration: 604800,
        protocol_fee_bps: 500,
        provider_allocations: [],
        deployment_progress: nil
      }
    end
  end

  def latest_draft_provider_allocations_for(contract)
    snapshot = contract.provider_allocation_snapshots.order(effective_from: :desc).first
    return [] unless snapshot

    snapshot.allocations.filter_map do |allocation|
      provider_address = Contract.normalize_address(allocation["provider_address"] || allocation["provider_label"])
      weight_bps = allocation["weight_bps"]&.to_i
      next if weight_bps.nil?

      {
        provider_address: provider_address.to_s,
        weight_bps:,
        provider_type: allocation["provider_type"].to_s,
        protocol_address: allocation["protocol_address"].to_s
      }
    end
  end

  def sync_provider_allocations_for(contract)
    result = SyncProviderAllocationsService.call(contract, effective_from: Time.current)
    return if result.success?

    Rails.logger.error("[Admin::ContractsController] Provider allocation sync failed for contract=#{contract.id}: #{result.error}")
    "Contract deployed, but provider allocation snapshot sync failed: #{result.error}"
  rescue StandardError => e
    Rails.logger.error("[Admin::ContractsController] Provider allocation sync crashed for contract=#{contract.id}: #{e.message}")
    "Contract deployed, but provider allocation snapshot sync failed: #{e.message}"
  end
end
