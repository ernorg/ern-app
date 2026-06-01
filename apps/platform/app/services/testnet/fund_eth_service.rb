# frozen_string_literal: true

module Testnet
  # Sets native ETH balance on an Anvil fork using anvil_setBalance.
  class FundEthService < BaseService
    def initialize(address:, amount:, rpc_url: nil)
      @address = address.downcase
      @amount = amount.to_f
      @rpc = EthRpcClient.new(rpc_url)
    end

    def call
      return failure(error: "Invalid address") unless @address.match?(/\A0x[0-9a-f]{40}\z/i)
      return failure(error: "Amount must be positive") unless @amount.positive?

      ensure_anvil_chain!

      wei = (@amount * 1e18).to_i
      hex_wei = "0x" + wei.to_s(16)

      @rpc.call("anvil_setBalance", [@address, hex_wei])

      success(address: @address, amount: @amount, wei:)
    rescue EthRpcClient::Error => e
      failure(error: "RPC error: #{e.message}")
    end

    private

    def ensure_anvil_chain!
      result = @rpc.call("eth_chainId")
      chain_id = result["result"].to_i(16)
      raise EthRpcClient::Error, "Not an Anvil chain (chain_id=#{chain_id})" unless chain_id == 31_337
    end
  end
end
