# frozen_string_literal: true

module Testnet
  # Simulates yield on a MockProvider by:
  #   1. Reading the provider's asset() address on-chain
  #   2. Funding the provider's token balance via anvil_setStorageAt
  #      (works with both MockERC20 and real mainnet-fork tokens like USDC/USDT)
  #   3. Calling simulateYield(uint256) to bump the provider's internal _balance
  class SimulateYieldService < BaseService
    DEPLOYER = "0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266"

    SIMULATE_YIELD_SIG = "0xe7ca856d" # simulateYield(uint256)
    ASSET_SIG          = "0x38d52e0f" # asset()
    BALANCE_OF_SIG     = "0x70a08231" # balanceOf(address)

    # Known balance mapping slot indices for mainnet tokens.
    # USDC: FiatTokenProxy → FiatTokenV2_2 (slot 9)
    # USDT: TetherToken (slot 2)
    KNOWN_BALANCE_SLOTS = {
      "0xa0b86991c6218b36c1d19d4a2e9eb0ce3606eb48" => 9,  # USDC
      "0xdac17f958d2ee523a2206206994597c13d831ec7" => 2   # USDT
    }.freeze

    FALLBACK_CANDIDATE_SLOTS = (0..20).to_a.freeze

    TOKEN_DECIMALS = {
      "usdc" => 6,
      "usdt" => 6,
      "wbtc" => 8
    }.freeze

    def initialize(provider_address:, token:, amount:, rpc_url: nil)
      @provider_address = provider_address.downcase
      @token = token.downcase
      @amount = amount.to_f
      @rpc = EthRpcClient.new(rpc_url)
    end

    def call
      return failure(error: "Invalid provider address") unless @provider_address.match?(/\A0x[0-9a-f]{40}\z/i)
      return failure(error: "Amount must be positive") unless @amount.positive?

      ensure_anvil_chain!

      decimals = TOKEN_DECIMALS[@token] || 6
      raw_amount = (@amount * (10**decimals)).to_i

      asset_address = read_provider_asset
      fund_provider_balance(asset_address, raw_amount)
      call_simulate_yield(raw_amount)

      success(provider: @provider_address, token: @token, amount: @amount, raw_amount:)
    rescue EthRpcClient::Error => e
      failure(error: "RPC error: #{e.message}")
    rescue StandardError => e
      Rails.logger.error("[SimulateYield] Unexpected error: #{e.class}: #{e.message}\n#{e.backtrace&.first(5)&.join("\n")}")
      failure(error: "#{e.class}: #{e.message}")
    end

    private

    def read_provider_asset
      result = @rpc.call("eth_call", [{
        to: @provider_address,
        data: ASSET_SIG
      }, "latest"])
      raw = result["result"]
      raise EthRpcClient::Error, "Could not read asset() from provider" if raw.nil? || raw == "0x"
      "0x" + raw[-40..]
    end

    def fund_provider_balance(asset_address, raw_amount)
      current_balance = read_balance(asset_address, @provider_address)
      target_balance = current_balance + raw_amount
      hex_value = "0x" + target_balance.to_s(16).rjust(64, "0")

      slots_to_try = if (known = KNOWN_BALANCE_SLOTS[asset_address.downcase])
        [known]
      else
        FALLBACK_CANDIDATE_SLOTS
      end

      slots_to_try.each do |slot_index|
        storage_slot = compute_balance_slot(@provider_address, slot_index)
        @rpc.call("anvil_setStorageAt", [asset_address, storage_slot, hex_value])

        new_balance = read_balance(asset_address, @provider_address)
        return if new_balance == target_balance

        original_hex = "0x" + current_balance.to_s(16).rjust(64, "0")
        @rpc.call("anvil_setStorageAt", [asset_address, storage_slot, original_hex])
      end

      raise EthRpcClient::Error,
        "Could not set balance for #{@token.upcase} (asset=#{asset_address}, holder=#{@provider_address}). " \
        "Tried slot(s): #{slots_to_try.join(', ')}. " \
        "Current balance: #{current_balance}, target: #{target_balance}."
    end

    def read_balance(token_address, holder)
      padded_holder = holder.delete_prefix("0x").rjust(64, "0")
      data = BALANCE_OF_SIG + padded_holder

      result = @rpc.call("eth_call", [{ to: token_address, data: }, "latest"])
      result["result"].to_i(16)
    end

    def compute_balance_slot(holder, slot_index)
      padded_holder = holder.delete_prefix("0x").rjust(64, "0")
      padded_slot = slot_index.to_s(16).rjust(64, "0")
      raw_data = [padded_holder + padded_slot].pack("H*")
      "0x" + Eth::Utils.keccak256(raw_data).unpack1("H*")
    end

    def call_simulate_yield(raw_amount)
      padded_amount = raw_amount.to_s(16).rjust(64, "0")
      data = SIMULATE_YIELD_SIG + padded_amount

      send_tx(@provider_address, data, "simulateYield")
    end

    def send_tx(to, data, label)
      @rpc.call("anvil_impersonateAccount", [DEPLOYER])

      tx_result = @rpc.call("eth_sendTransaction", [{
        from: DEPLOYER,
        to:,
        data:,
        gas: "0x493e0"
      }])

      tx_hash = tx_result["result"]

      # Staging Anvil uses interval mining (10s), so the tx may not be mined
      # immediately. Force-mine a block, then poll for the receipt.
      @rpc.call("evm_mine") rescue nil

      status = nil
      5.times do
        receipt = @rpc.call("eth_getTransactionReceipt", [tx_hash])
        status = receipt.dig("result", "status")
        break if status
        sleep 2
      end

      raise EthRpcClient::Error, "#{label} transaction not mined (tx: #{tx_hash})" if status.nil?
      raise EthRpcClient::Error, "#{label} transaction reverted (tx: #{tx_hash})" unless status == "0x1"
    ensure
      @rpc.call("anvil_stopImpersonatingAccount", [DEPLOYER]) rescue nil
    end

    def ensure_anvil_chain!
      result = @rpc.call("eth_chainId")
      chain_id = result["result"].to_i(16)
      raise EthRpcClient::Error, "Not an Anvil chain (chain_id=#{chain_id})" unless chain_id == 31_337
    end
  end
end
