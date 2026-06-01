# frozen_string_literal: true

module Testnet
  # Funds an ERC20 token balance on an Anvil fork using anvil_setStorageAt.
  #
  # ERC20 balances live in a mapping(address => uint256). The storage slot for a
  # given holder is keccak256(abi.encode(holder, balanceSlotIndex)). Because slot
  # indices vary across implementations (and proxies shift them), we probe
  # candidate slots and verify via balanceOf after writing.
  class FundWalletService < BaseService
    CANDIDATE_SLOTS = (0..20).to_a.freeze

    TOKEN_DECIMALS = {
      "usdc" => 6,
      "usdt" => 6,
      "wbtc" => 8
    }.freeze

    BALANCE_OF_SELECTOR = "70a08231"

    def initialize(address:, token:, amount:, rpc_url: nil)
      @address = address.downcase
      @token = token.downcase
      @amount = amount.to_f
      @rpc = EthRpcClient.new(rpc_url)
    end

    def call
      return failure(error: "Unknown token: #{@token}") unless TOKEN_DECIMALS.key?(@token)
      return failure(error: "Invalid address") unless @address.match?(/\A0x[0-9a-f]{40}\z/i)
      return failure(error: "Amount must be positive") unless @amount.positive?

      ensure_anvil_chain!

      token_address = resolve_token_address
      return failure(error: "Token address not configured for #{@token}") unless token_address

      decimals = TOKEN_DECIMALS[@token]
      raw_amount = (@amount * (10**decimals)).to_i
      hex_value = "0x" + raw_amount.to_s(16).rjust(64, "0")

      slot_index = find_balance_slot(token_address, raw_amount, hex_value)
      return failure(error: "Could not find balance storage slot for #{@token.upcase}. Tried slots 0-20.") unless slot_index

      success(
        address: @address,
        token: @token,
        amount: @amount,
        raw_amount:
      )
    rescue EthRpcClient::Error => e
      failure(error: "RPC error: #{e.message}")
    end

    private

    def find_balance_slot(token_address, raw_amount, hex_value)
      original_balance = read_balance(token_address)

      CANDIDATE_SLOTS.each do |slot_index|
        storage_slot = compute_balance_slot(@address, slot_index)
        @rpc.call("anvil_setStorageAt", [token_address, storage_slot, hex_value])

        current = read_balance(token_address)
        return slot_index if current == raw_amount

        # Revert: write back zeros so we don't corrupt storage on wrong slots
        @rpc.call("anvil_setStorageAt", [token_address, storage_slot, "0x" + "0" * 64])
      end

      nil
    end

    def read_balance(token_address)
      padded_address = @address.delete_prefix("0x").rjust(64, "0")
      data = "0x#{BALANCE_OF_SELECTOR}#{padded_address}"

      result = @rpc.call("eth_call", [{ to: token_address, data: }, "latest"])
      result["result"].to_i(16)
    end

    def resolve_token_address
      key = "VITE_#{@token.upcase}_ADDRESS"
      ENV[key]&.downcase
    end

    def compute_balance_slot(holder, slot_index)
      padded_holder = holder.delete_prefix("0x").rjust(64, "0")
      padded_slot = slot_index.to_s(16).rjust(64, "0")
      raw_data = [padded_holder + padded_slot].pack("H*")
      "0x" + Eth::Utils.keccak256(raw_data).unpack1("H*")
    end

    def ensure_anvil_chain!
      result = @rpc.call("eth_chainId")
      chain_id = result["result"].to_i(16)
      raise EthRpcClient::Error, "Not an Anvil chain (chain_id=#{chain_id})" unless chain_id == 31_337
    end
  end
end
