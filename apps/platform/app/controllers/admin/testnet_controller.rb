# frozen_string_literal: true

module Admin
  class TestnetController < BaseController
    before_action :reject_in_production!

    TOKENS = [
      { key: "usdc", label: "USDC", decimals: 6 },
      { key: "usdt", label: "USDT", decimals: 6 },
      { key: "wbtc", label: "WBTC", decimals: 8 }
    ].freeze

    def index
      render inertia: "admin/testnet", props: {
        tokens: TOKENS,
        contracts: active_contracts,
        chain_id: current_chain_id
      }
    end

    def fund_wallet
      result = Testnet::FundWalletService.call(
        address: params[:address],
        token: params[:token],
        amount: params[:amount]
      )

      if result.success?
        render json: { success: true, message: "Funded #{result.amount} #{params[:token].upcase} to #{truncate_address(result.address)}" }
      else
        render json: { success: false, message: result.error }, status: :unprocessable_entity
      end
    end

    def fund_eth
      result = Testnet::FundEthService.call(
        address: params[:address],
        amount: params[:amount]
      )

      if result.success?
        render json: { success: true, message: "Set #{result.amount} ETH on #{truncate_address(result.address)}" }
      else
        render json: { success: false, message: result.error }, status: :unprocessable_entity
      end
    end

    def simulate_yield
      result = Testnet::SimulateYieldService.call(
        provider_address: params[:provider_address],
        token: params[:token],
        amount: params[:amount]
      )

      if result.success?
        render json: { success: true, message: "Simulated #{result.amount} #{params[:token].upcase} yield on provider #{truncate_address(result.provider)}" }
      else
        render json: { success: false, message: result.error }, status: :unprocessable_entity
      end
    end

    private

    def active_contracts
      Contract.active.map do |c|
        {
          id: c.id,
          name: c.name,
          underlying_asset: c.underlying_asset,
          address: (c.address rescue nil)
        }
      end
    end

    def current_chain_id
      rpc = EthRpcClient.new
      result = rpc.call("eth_chainId")
      result["result"].to_i(16)
    rescue StandardError
      nil
    end

    def reject_in_production!
      head :not_found if ENV["APP_REAL_ENV"]&.downcase == "production"
    end

    def truncate_address(address)
      "#{address[0..5]}...#{address[-4..]}"
    end
  end
end
