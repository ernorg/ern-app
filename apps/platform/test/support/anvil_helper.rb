# frozen_string_literal: true

require "net/http"
require "json"

# Helper module for integration tests that run against a local Anvil blockchain.
module AnvilHelper
  ANVIL_URL = ENV.fetch("ANVIL_URL", "http://localhost:8545")

  HARVESTER_PRIVATE_KEY = "fake-private-key"

  CONTRACT_ADDRESSES = {
    ern_usdc: "0x4ed7c70F96B99c776995fB64377f0d4aB3B0e1C1".downcase,
    ern_usdt: "0x322813Fd9A801c5507c9de605d63CEA4f2CE6c44".downcase,
    usdc: "0x5FbDB2315678afecb367f032d93F642f64180aa3".downcase,
    usdt: "0xe7f1725E7734CE288F8367e1Bb143E90bb3F0512".downcase,
    wbtc: "0x9fE46736679d2D9a65F0992F2272dE9f3c7fa6e0".downcase,
    multicall: "0x959922bE3CAee4b8Cd9a407cc3ac1C251C2007B1".downcase,
    rewards_distributor: "0xa85233C63b9Ee964Add6F2cffe00Fd84eb32338f".downcase
  }.freeze

  MAIN_DEV_WALLET = "0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266"
  MAIN_DEV_WALLET_PK = "0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80"

  # Function selectors
  GET_AAVE_POOL_SELECTOR = "0x13561b55"        # getAavePool()
  GET_AAVE_UNDERLYING_SELECTOR = "0x07b9701a"  # getAaveUnderlying()
  SIMULATE_YIELD_SELECTOR = "0x2e2871f9"       # simulateYield(address,address,uint256)

  MNEMONIC = "test test test test test test test test test test test junk"

  # === Anvil lifecycle ===

  def anvil_running?
    uri = URI.parse(ANVIL_URL)
    http = Net::HTTP.new(uri.host, uri.port)
    http.open_timeout = 2
    http.read_timeout = 2

    request = Net::HTTP::Post.new("/")
    request.body = { jsonrpc: "2.0", method: "eth_blockNumber", params: [], id: 1 }.to_json
    request["Content-Type"] = "application/json"

    response = http.request(request)
    result = JSON.parse(response.body)
    result["result"].present?
  rescue Errno::ECONNREFUSED, Net::OpenTimeout, Net::ReadTimeout, JSON::ParserError
    false
  end

  def skip_unless_anvil
    skip "Anvil not running on #{ANVIL_URL}. Start with: anvil" unless anvil_running?
  end

  def skip_unless_contract_deployed(address, contract_name: "Contract")
    code = anvil_eth_get_code(address)
    return if code.present? && code != "0x"

    skip "#{contract_name} not deployed at #{address}. Run: deploy_v1_contracts!"
  end

  def reset_anvil
    parse_anvil_rpc_result!("anvil_reset")
  end

  def snapshot_anvil
    parse_anvil_rpc_result!("evm_snapshot")
  end

  def revert_anvil(snapshot_id)
    result = parse_anvil_rpc_result!("evm_revert", [snapshot_id])
    raise "evm_revert returned false for snapshot #{snapshot_id}" unless result

    result
  end

  # === Contract deployment ===

  # Deploy v1 contracts to Anvil if not already deployed.
  # Resets Anvil to get a clean nonce-zero state, then runs the minimal
  # HarvestTestDeploy forge script whose deploy order matches CONTRACT_ADDRESSES.
  def deploy_v1_contracts!
    code = anvil_eth_get_code(CONTRACT_ADDRESSES[:ern_usdc])
    return if code.present? && code != "0x"

    contracts_dir = Rails.root.join("contracts", "v1")

    reset_anvil

    output = `cd #{contracts_dir} && \
      FOUNDRY_PROFILE=deploy forge script HarvestTestDeploy \
        --rpc-url #{ANVIL_URL} \
        --broadcast \
        --mnemonics "#{MNEMONIC}" \
        --sender #{MAIN_DEV_WALLET} 2>&1`

    unless $?.success?
      raise "Failed to deploy v1 contracts to Anvil:\n#{output}"
    end

    code = anvil_eth_get_code(CONTRACT_ADDRESSES[:ern_usdc])
    unless code.present? && code != "0x"
      raise "Deploy succeeded but ernUSDC has no bytecode at #{CONTRACT_ADDRESSES[:ern_usdc]}"
    end
  end

  # === Yield generation ===

  # Generate yield by calling MockAavePool.simulateYield directly via Anvil RPC.
  def generate_yield_via_rpc(ern_address, amount)
    aave_pool = decode_address(anvil_eth_call(to: ern_address, data: GET_AAVE_POOL_SELECTOR))
    a_token   = decode_address(anvil_eth_call(to: ern_address, data: GET_AAVE_UNDERLYING_SELECTOR))

    calldata = SIMULATE_YIELD_SELECTOR +
      a_token.delete_prefix("0x").downcase.rjust(64, "0") +
      ern_address.delete_prefix("0x").downcase.rjust(64, "0") +
      pad_hex(amount)

    anvil_impersonate_send(from: MAIN_DEV_WALLET, to: aave_pool, data: calldata)
  end

  # Generate yield via forge script (legacy)
  def generate_yield
    contracts_dir = Rails.root.join("contracts", "v1")

    output = `cd #{contracts_dir} && forge script script/GenerateYield.s.sol --broadcast --rpc-url #{ANVIL_URL} --sig 'run()' --private-key #{MAIN_DEV_WALLET_PK} 2>&1`
    result = $?.success?

    Rails.logger.error "[AnvilHelper] Failed to generate yield: #{output}" unless result
    result
  end

  # Generate yield with a specific amount (in base units, e.g., 500e6 for 500 USDC)
  def generate_yield_amount(amount)
    contracts_dir = Rails.root.join("contracts", "v1")

    output = `cd #{contracts_dir} && forge script script/GenerateYield.s.sol --broadcast --rpc-url #{ANVIL_URL} --sig 'run(uint256)' #{amount} --private-key #{MAIN_DEV_WALLET_PK} 2>&1`
    result = $?.success?

    Rails.logger.error "[AnvilHelper] Failed to generate yield: #{output}" unless result
    result
  end

  # === Environment / record setup ===

  def setup_anvil_env
    ENV["ETH_RPC_URL"] = ANVIL_URL
    ENV["HARVESTER_PRIVATE_KEY"] = HARVESTER_PRIVATE_KEY
    ENV["VITE_ANVIL_USDC_ADDRESS"] = CONTRACT_ADDRESSES[:ern_usdc]
    ENV["VITE_ANVIL_USDT_ADDRESS"] = CONTRACT_ADDRESSES[:ern_usdt]
    ENV["VITE_USDC_ADDRESS"] = CONTRACT_ADDRESSES[:usdc]
    ENV["VITE_USDT_ADDRESS"] = CONTRACT_ADDRESSES[:usdt]
    ENV["VITE_WBTC_ADDRESS"] = CONTRACT_ADDRESSES[:wbtc]
  end

  def create_anvil_usdc_contract
    Contract.find_by(name: "anvilUSDC") || Contract.create!(
      name: "anvilUSDC",
      address: CONTRACT_ADDRESSES[:ern_usdc],
      underlying_asset: "USDC",
      decimals: 6,
      active: true,
      start_block: 0
    )
  end

  def create_anvil_usdt_contract
    Contract.find_by(name: "anvilUSDT") || Contract.create!(
      name: "anvilUSDT",
      address: CONTRACT_ADDRESSES[:ern_usdt],
      underlying_asset: "USDT",
      decimals: 6,
      active: true,
      start_block: 0
    )
  end

  private

  def parse_anvil_rpc_result!(method, params = [])
    response = anvil_rpc(method, params)
    raise "anvil_rpc(#{method}) returned nil (connection failed)" unless response

    body = JSON.parse(response.body)

    if body.key?("error")
      raise "anvil_rpc(#{method}) JSON-RPC error: #{body["error"].inspect}"
    end

    unless body.key?("result")
      raise "anvil_rpc(#{method}) missing 'result' in response: #{body.inspect}"
    end

    body["result"]
  end

  def anvil_rpc(method, params = [])
    uri = URI.parse(ANVIL_URL)
    http = Net::HTTP.new(uri.host, uri.port)
    http.open_timeout = 2
    http.read_timeout = 5

    request = Net::HTTP::Post.new("/")
    request.body = { jsonrpc: "2.0", method:, params:, id: 1 }.to_json
    request["Content-Type"] = "application/json"

    http.request(request)
  rescue SocketError, Errno::ECONNREFUSED, Errno::ECONNRESET, Errno::EHOSTUNREACH,
         Net::OpenTimeout, Net::ReadTimeout => e
    Rails.logger.warn "[AnvilHelper] #{method} failed: #{e.message}"
    nil
  end

  def anvil_eth_get_code(address)
    response = anvil_rpc("eth_getCode", [ address, "latest" ])
    return nil unless response

    body = JSON.parse(response.body)
    return nil if body["error"]

    body["result"]
  rescue JSON::ParserError
    nil
  end

  def anvil_eth_call(to:, data:)
    parse_anvil_rpc_result!("eth_call", [{ to:, data: }, "latest"])
  end

  def anvil_impersonate_send(from:, to:, data:)
    parse_anvil_rpc_result!("anvil_impersonateAccount", [from])
    tx_hash = parse_anvil_rpc_result!("eth_sendTransaction", [{ from:, to:, data:, gas: "0x01312D00" }])
    parse_anvil_rpc_result!("anvil_stopImpersonatingAccount", [from])
    tx_hash
  end

  def pad_hex(value, bytes: 32)
    value.to_s(16).rjust(bytes * 2, "0")
  end

  def decode_address(hex_word)
    "0x#{hex_word[-40..]}"
  end
end
