# frozen_string_literal: true

require "eth"
require "digest"

# Client for signing and sending Ethereum transactions.
# Uses EthRpcClient for all JSON-RPC communication.
#
# Features:
#   - Advisory lock to prevent nonce race conditions
#   - Gas price cap (safety rail against gas spikes)
#   - Gas estimation with 20% buffer
#   - Chain ID cross-validation
#   - Wall-clock confirmation timeout
#
class EthTransactionClient
  class TransactionError < StandardError; end
  class ConfirmationTimeoutError < TransactionError; end

  # Function selectors (keccak256 of function signature, first 4 bytes)
  CAN_HARVEST_SELECTOR = "0x1064ac15" # keccak256("canHarvest()")[:4]
  HARVEST_SELECTOR = "0xddc63262" # keccak256("harvest(uint256)")[:4]
  HARVEST_V2_SELECTOR = "0x707093b1" # keccak256("harvest(address[],uint256,address,bytes)")[:4]
  ADD_ALLOCATIONS_SELECTOR = "0x2330baef" # keccak256("addAllocations(address,(address,uint256)[])")[:4]
  CLAIMABLE_SELECTOR = "0xd4570c1c" # keccak256("claimable(address,address)")[:4]
  CLAIM_FOR_SELECTOR = "0x94ec36a7" # keccak256("claimFor(address,address[])")[:4]
  EARNED_SELECTOR = "0x008cc262" # keccak256("earned(address)")[:4]
  GET_PROVIDERS_SELECTOR = "0xedc922a9" # keccak256("getProviders()")[:4]
  GET_APPROVED_ROUTERS_SELECTOR = "0x9f09ea14" # keccak256("getApprovedRouters()")[:4]
  TOTAL_ASSETS_SELECTOR = "0x01e1d114" # keccak256("totalAssets()")[:4]
  TOTAL_DEPOSITED_SELECTOR = "0xff50abdc" # keccak256("totalDeposited()")[:4]
  PROVIDER_STATUS_SELECTOR = "0x11cc8ea7" # keccak256("providerStatus(address)")[:4]
  TARGET_ALLOCATION_SELECTOR = "0x7073c913" # keccak256("targetAllocation(address)")[:4]
  PROVIDER_NAME_SELECTOR = "0x06fdde03" # keccak256("name()")[:4]

  DEFAULT_CONFIRMATION_TIMEOUT = 120 # seconds
  DEFAULT_POLL_INTERVAL = 5 # seconds
  DEFAULT_GAS_LIMIT = 500_000

  # Gas price caps (in wei)
  MAX_GAS_PRICE_CAP = 300 * 10**9 # 300 gwei

  # Gas estimate buffer (20%)
  GAS_ESTIMATE_BUFFER = 1.2

  def initialize(private_key:, rpc_url: nil, chain_id: nil)
    @private_key = normalize_private_key(private_key)
    @rpc_url = rpc_url
    @configured_chain_id = chain_id
    @key = Eth::Key.new(priv: @private_key) if @private_key
  end

  # Check if contract can harvest
  # Returns [can_harvest, yield_amount]
  def can_harvest?(contract_address)
    response = rpc_client.call("eth_call", [
      { to: contract_address, data: CAN_HARVEST_SELECTOR },
      "latest"
    ])

    result = response["result"]
    return [ false, 0 ] unless result && result != "0x"

    # canHarvest returns (bool, uint256)
    # First 32 bytes = bool, next 32 bytes = uint256
    data = result.delete_prefix("0x")
    can_harvest = data[0, 64].to_i(16) != 0
    yield_amount = data[64, 64].to_i(16)

    [ can_harvest, yield_amount ]
  rescue StandardError => e
    Rails.logger.error "[EthTransactionClient] Failed to check canHarvest: #{e.message}"
    [ false, 0 ]
  end

  # Send harvest transaction
  # Returns transaction hash
  def harvest(contract_address, min_out: 0)
    raise TransactionError, "No private key configured" unless @key

    # Encode harvest(uint256 minOut) call data
    min_out_hex = min_out.to_s(16).rjust(64, "0")
    data = "#{HARVEST_SELECTOR}#{min_out_hex}"

    send_transaction(to: contract_address, data:)
  end

  # Send V2 harvest transaction
  # harvest(address[] providers, uint256 minRate, address router, bytes swapData)
  # Returns transaction hash
  def harvest_v2(contract_address, providers:, min_rate:, router:, swap_data:)
    raise TransactionError, "No private key configured" unless @key

    data = encode_harvest_v2(providers:, min_rate:, router:, swap_data:)
    send_transaction(to: contract_address, data:)
  end

  # Send addAllocations transaction to the RewardsDistributor contract.
  # @param contract_address [String] RewardsDistributor contract address
  # @param token [String] Reward token address
  # @param allocations [Hash<String, String|Integer>] { wallet_address => amount } mapping
  # Returns transaction hash
  def allocate(contract_address, token:, allocations:)
    raise TransactionError, "No private key configured" unless @key

    items = allocations.map { |addr, amount| [ addr, amount.to_i ] }
    data = encode_add_allocations(token, items)

    send_transaction(to: contract_address, data:)
  end

  # Check if a given user has claimable tokens on the reward contract
  # @param contract_address [String] RewardsDistributor contract address
  # @param token [String] Reward token address
  # @param user [String] User address
  # @return [Boolean, Integer] [has_claimable, amount]
  def claimable?(contract_address, token, user)
    data = CLAIMABLE_SELECTOR + pad_address(token) + pad_address(user)
    response = rpc_client.call("eth_call", [ { to: contract_address, data: }, "latest" ])
    result = response["result"]
    return [ false, 0 ] unless result && result != "0x"

    # claimable returns uint256
    amount = result.delete_prefix("0x").to_i(16)

    [ amount > 0, amount ]
  end

  # Send claimFor transaction to the RewardsDistributor contract.
  # Claims tokens on behalf of multiple users, sending directly to them.
  # @param contract_address [String] RewardsDistributor contract address
  # @param token [String] Reward token address
  # @param users [Array<String>] Array of user wallet addresses to claim for
  # Returns transaction hash
  def claim_for(contract_address, token, users)
    raise TransactionError, "No private key configured" unless @key

    data = encode_claim_for(token, users)

    send_transaction(to: contract_address, data:)
  end

  # Read-only contract calls used by background jobs.
  # Supports the function signatures currently needed by the app.
  def call_contract(contract_address, function_signature, *args)
    data = case function_signature
    when "earned(address)"
      EARNED_SELECTOR + pad_address(args.fetch(0))
    when "getProviders()"
      GET_PROVIDERS_SELECTOR
    when "getApprovedRouters()"
      GET_APPROVED_ROUTERS_SELECTOR
    when "totalAssets()"
      TOTAL_ASSETS_SELECTOR
    when "totalDeposited()"
      TOTAL_DEPOSITED_SELECTOR
    when "providerStatus(address)"
      PROVIDER_STATUS_SELECTOR + pad_address(args.fetch(0))
    when "targetAllocation(address)"
      TARGET_ALLOCATION_SELECTOR + pad_address(args.fetch(0))
    when "name()"
      PROVIDER_NAME_SELECTOR
    else
      raise ArgumentError, "Unsupported call_contract signature: #{function_signature}"
    end

    response = rpc_client.call("eth_call", [ { to: contract_address, data: }, "latest" ])
    result = response["result"]
    return nil if result.nil? || result == "0x"

    case function_signature
    when "earned(address)", "totalAssets()", "totalDeposited()", "providerStatus(address)", "targetAllocation(address)"
      decode_uint256_result(result)
    when "getProviders()", "getApprovedRouters()"
      decode_address_array_result(result)
    when "name()"
      decode_string_result(result)
    end
  end

  # Send an arbitrary transaction (signs, sends, returns tx hash).
  # Wraps nonce fetch + gas estimation + signing in an advisory lock.
  def send_transaction(to:, data:, gas_limit: nil)
    raise TransactionError, "No private key configured" unless @key

    with_advisory_lock do
      nonce = get_nonce
      gas_price = get_capped_gas_price
      gas_limit ||= estimate_gas(to, data)

      validate_chain_id!

      tx = build_transaction(to:, data:, nonce:, gas_limit:, gas_price:)
      signed_tx = sign_transaction(tx)
      tx_hash = send_raw_transaction(signed_tx)

      Rails.logger.info "[EthTransactionClient] Sent transaction: #{tx_hash}"
      tx_hash
    end
  end

  # Wait for transaction confirmation
  # Returns transaction receipt
  def wait_for_confirmation(tx_hash, timeout: DEFAULT_CONFIRMATION_TIMEOUT, poll_interval: DEFAULT_POLL_INTERVAL)
    start_time = Time.current
    receipt = nil

    while Time.current - start_time < timeout
      receipt = get_transaction_receipt(tx_hash)

      if receipt
        status = receipt["status"]&.to_i(16)

        if status == 1
          Rails.logger.info "[EthTransactionClient] Transaction confirmed: #{tx_hash}"
          return receipt
        elsif status == 0
          raise TransactionError, "Transaction reverted: #{tx_hash}"
        end
      end

      sleep poll_interval
    end

    raise ConfirmationTimeoutError, "Transaction confirmation timeout after #{timeout}s: #{tx_hash}"
  end

  # Get transaction receipt
  def get_transaction_receipt(tx_hash)
    response = rpc_client.call("eth_getTransactionReceipt", [ tx_hash ])
    response["result"]
  end

  # Get sender address
  def address
    @key&.address&.to_s&.downcase
  end

  private

  # Use a Postgres advisory lock to ensure only one transaction is sent at a time
  # for a given address. This prevents nonce race conditions when multiple jobs
  # try to send simultaneously.
  def with_advisory_lock
    # Use address hash as lock key (ensure it fits in bigint)
    # Postgres bigint is signed 64-bit
    lock_key = Digest::MD5.hexdigest(address).to_i(16) % 2**63

    # Postgres advisory lock blocks by default until acquired
    # Suppress "unknown OID 2278" warning — pg_advisory_lock returns void which
    # the pg gem doesn't recognize. This is harmless and expected.
    silence_warnings do
      ActiveRecord::Base.connection.exec_query("SELECT pg_advisory_lock($1)", "advisory_lock", [ lock_key ])
    end
    begin
      yield
    ensure
      silence_warnings do
        ActiveRecord::Base.connection.exec_query("SELECT pg_advisory_unlock($1)", "advisory_unlock", [ lock_key ])
      end
    end
  end

  def get_nonce
    response = rpc_client.call("eth_getTransactionCount", [ address, "pending" ])
    response["result"].to_i(16)
  end

  def estimate_gas(to, data)
    response = rpc_client.call("eth_estimateGas", [ { from: address, to:, data: } ])
    estimated = response["result"].to_i(16)

    # Add 20% buffer, fall back to default if estimation returns 0
    if estimated > 0
      (estimated * GAS_ESTIMATE_BUFFER).to_i
    else
      DEFAULT_GAS_LIMIT
    end
  rescue StandardError => e
    Rails.logger.warn "[EthTransactionClient] Gas estimation failed, using default (#{DEFAULT_GAS_LIMIT}): #{e.message}"
    DEFAULT_GAS_LIMIT
  end

  def get_capped_gas_price
    gas_price = get_gas_price
    [ gas_price, MAX_GAS_PRICE_CAP ].min
  end

  def get_gas_price
    response = rpc_client.call("eth_gasPrice", [])
    response["result"].to_i(16)
  end

  def get_chain_id
    response = rpc_client.call("eth_chainId", [])
    response["result"].to_i(16)
  end

  def validate_chain_id!
    return unless @configured_chain_id

    rpc_chain_id = get_chain_id
    return if rpc_chain_id == @configured_chain_id

    raise TransactionError, "RPC chain_id mismatch: rpc=#{rpc_chain_id}, config=#{@configured_chain_id}"
  end

  def chain_id
    @resolved_chain_id ||= @configured_chain_id || get_chain_id
  end

  def build_transaction(to:, data:, nonce:, gas_limit:, gas_price:)
    Eth::Tx.new({
      nonce:,
      gas_price:,
      gas_limit:,
      to:,
      value: 0,
      data:,
      chain_id:
    })
  end

  def sign_transaction(tx)
    tx.sign(@key)
    tx.hex
  end

  def send_raw_transaction(signed_tx)
    response = rpc_client.call("eth_sendRawTransaction", [ signed_tx ])

    if response["error"]
      raise TransactionError, "Failed to send transaction: #{response['error']['message']}"
    end

    response["result"]
  end

  def rpc_client
    @rpc_client ||= EthRpcClient.new(@rpc_url || default_rpc_url)
  end

  # ABI encoding for addAllocations(address token, (address user, uint256 amount)[] items)
  def encode_add_allocations(token, allocations)
    token_padded = pad_address(token)
    array_offset = "0000000000000000000000000000000000000000000000000000000000000040"
    array_length = pad_uint256(allocations.size)

    encoded_allocations = allocations.map do |addr, amount|
      pad_address(addr) + pad_uint256(amount)
    end.join

    ADD_ALLOCATIONS_SELECTOR + token_padded + array_offset + array_length + encoded_allocations
  end

  # ABI encoding for claimFor(address token, address[] users)
  def encode_claim_for(token, users)
    token_padded = pad_address(token)
    # Dynamic array offset: 2 head slots (token + pointer) = 0x40
    array_offset = "0000000000000000000000000000000000000000000000000000000000000040"
    array_length = pad_uint256(users.size)

    encoded_users = users.map { |addr| pad_address(addr) }.join

    CLAIM_FOR_SELECTOR + token_padded + array_offset + array_length + encoded_users
  end

  # ABI encoding for harvest(address[] providers, uint256 minRate, address router, bytes swapData)
  def encode_harvest_v2(providers:, min_rate:, router:, swap_data:)
    provider_list = Array(providers).map { |p| p.to_s }
    encoded_providers = encode_address_array(provider_list)
    encoded_swap_data = encode_bytes(swap_data)

    providers_offset = 128 # 4 head slots * 32 bytes
    swap_data_offset = providers_offset + (encoded_providers.length / 2)

    HARVEST_V2_SELECTOR +
      pad_uint256(providers_offset) +
      pad_uint256(min_rate) +
      pad_address(router) +
      pad_uint256(swap_data_offset) +
      encoded_providers +
      encoded_swap_data
  end

  def encode_address_array(addresses)
    pad_uint256(addresses.length) + addresses.map { |addr| pad_address(addr) }.join
  end

  def encode_bytes(hex)
    normalized = hex.to_s.delete_prefix("0x")
    raise ArgumentError, "swap_data must have even-length hex" if normalized.length.odd?

    byte_length = normalized.length / 2
    padded_hex = normalized.ljust(((normalized.length + 63) / 64) * 64, "0")

    pad_uint256(byte_length) + padded_hex
  end

  def decode_uint256_result(hex)
    hex.delete_prefix("0x").to_i(16).to_s
  end

  def decode_address_array_result(hex)
    data = hex.delete_prefix("0x")
    return [] if data.empty?

    offset = data[0, 64].to_i(16)
    length_index = offset * 2
    array_length = data[length_index, 64].to_i(16)
    start_index = length_index + 64

    Array.new(array_length) do |index|
      word = data[start_index + (index * 64), 64]
      "0x#{word[-40..]}".downcase
    end
  end

  def decode_string_result(hex)
    data = hex.delete_prefix("0x")
    return "" if data.length < 128

    offset = data[0, 64].to_i(16) * 2
    length = data[offset, 64].to_i(16)
    start = offset + 64
    [data[start, length * 2]].pack("H*").force_encoding("UTF-8")
  end

  def pad_address(address)
    address.delete_prefix("0x").downcase.rjust(64, "0")
  end

  def pad_uint256(value)
    value.to_i.to_s(16).rjust(64, "0")
  end

  def normalize_private_key(key)
    return nil if key.nil? || key.empty?

    # Strip whitespace and remove 0x prefix if present
    key.strip.delete_prefix("0x")
  end

  def default_rpc_url
    Config.get("eth_rpc_url") || ENV.fetch("ETH_RPC_URL", nil)
  end
end
