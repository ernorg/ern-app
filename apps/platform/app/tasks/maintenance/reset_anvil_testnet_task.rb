# frozen_string_literal: true

module Maintenance
  # Resets staging data for the Anvil testnet:
  # 1. Verifies we're on an Anvil chain (31337)
  # 2. Destroys harvests, claims, and contract events
  # 3. Resets last_indexed_block so the poller re-scans from start_block
  #
  # For a full chain reset, redeploy the Anvil Render service first
  # (which re-forks mainnet and redeploys QA.s.sol), then run this task.
  class ResetAnvilTestnetTask < MaintenanceTasks::Task
    no_collection

    def process
      raise "This task is disabled in production" if ENV["APP_REAL_ENV"]&.downcase == "production"

      @rpc = EthRpcClient.new
      ensure_anvil_chain!(@rpc)
      destroy_harvests_and_events!
      seed_qa_contracts!

      Rails.logger.info("[ResetAnvilTestnet] Complete")
    end

    private

    def ensure_anvil_chain!(rpc)
      result = rpc.call("eth_chainId")
      chain_id = result["result"].to_i(16)
      raise "Not an Anvil chain (chain_id=#{chain_id})" unless chain_id == 31_337
    end

    # Deterministic Anvil addresses from Dev scripts
    #
    # Deployer in both scripts:
    #   0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266
    #
    # V1 (contracts/v1/script/Dev.s.sol):
    # - ernUSDC is deployed at nonce 12
    # - ernUSDT is deployed at nonce 13
    #
    # V2 (contracts/v2/script/Dev.s.sol):
    # - ernUSDCV2 proxy is deployed at nonce 5
    # - ernUSDTV2 proxy is deployed at nonce 11
    QA_CONTRACTS = [
      {
        name: "ernUSDC",
        address: "0x1416094708F0F592332EE0E4D36f0FcE99915dE5",
        underlying_asset: "USDC",
        contract_version: 1,
        decimals: 6
      },
      {
        name: "ernUSDT",
        address: "0xc761B1bf923BA0a6B96F6F8F7BAb821d95f82c11",
        underlying_asset: "USDT",
        contract_version: 1,
        decimals: 6
      },
      {
        name: "ernUSDCV2",
        address: "0xda8cf0261478549D0Ff5E1fFc79Ee6261007a97e",
        underlying_asset: "USDC",
        contract_version: 2,
        decimals: 6
      },
      {
        name: "ernUSDTV2",
        address: "0xe11e74EBc20CA5FE866e3eB9304a6142148953f7",
        underlying_asset: "USDT",
        contract_version: 2,
        decimals: 6
      }
    ].freeze

    def seed_qa_contracts!
      Contract.destroy_all
      QA_CONTRACTS.each do |attrs|
        deploy_block = deploy_block_for(attrs[:address])
        contract = Contract.find_or_initialize_by(name: attrs[:name])
        contract.assign_attributes(**attrs, start_block: deploy_block, last_indexed_block: 0)
        contract.save!
        Rails.logger.info("[ResetAnvilTestnet] #{attrs[:name]} deployed at block #{deploy_block}")
      end
      Rails.logger.info("[ResetAnvilTestnet] Seeded #{QA_CONTRACTS.size} QA contracts")
    end

    # Binary search for the earliest block where `eth_getCode` returns non-empty
    # bytecode, i.e. the block the contract was deployed in.
    def deploy_block_for(address)
      latest_hex = @rpc.call("eth_blockNumber")["result"]
      latest = latest_hex.to_i(16)

      lo = 0
      hi = latest

      while lo < hi
        mid = (lo + hi) / 2
        code = @rpc.call("eth_getCode", [address, "0x#{mid.to_s(16)}"])["result"]
        if code && code != "0x"
          hi = mid
        else
          lo = mid + 1
        end
      end

      lo
    end

    def destroy_harvests_and_events!
      ActiveRecord::Base.transaction do
        harvests_count = Harvest.count
        events_count = ContractEvent.count

        Harvest.destroy_all
        Claim.destroy_all
        ContractEvent.destroy_all

        Rails.logger.info(
          "[ResetAnvilTestnet] Destroyed #{harvests_count} harvests and #{events_count} contract events"
        )
      end
    end
  end
end
