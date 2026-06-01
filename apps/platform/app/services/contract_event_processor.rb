# frozen_string_literal: true

# Decodes and persists on-chain logs as ContractEvent rows, then processes pending
# rows by dispatching to small handlers that only publish ActiveSupport::Notification
# events (e.g. `contract.deposit`, `contract.rewards_claimed`). Side effects and
# downstream domain work live in `app/events/**/*_subscriber.rb` classes loaded
# from `config/initializers/events.rb`.
#
# Used by ContractEventPollerJob (RPC polling) and the Alchemy webhook.
#
# Usage:
#   processor = ContractEventProcessor.new
#   processor.store_event(log)           # Store a single eth_getLogs-formatted log
#   processor.process_pending_events     # Process all unprocessed events
class ContractEventProcessor
  include Publisher

  # Event signatures (keccak256 hashes of event definitions)
  # Generated with: cast sig-event "EventName(type1,type2,...)"
  EVENT_SIGNATURES = {
    # --- Ern-specific events ---
    # Deposit(address indexed user, uint256 amount)
    "0xe1fffcc4923d04b559f4d29a8bfc6cda04eb5b0d3c460751c2402c5c5cc9109c" => "Deposit",
    # Withdraw(address indexed user, uint256 amount, uint256 fee)
    "0xf279e6a1f5e320cca91135676d9cb6e44ca8a08c0b88342bcdb1144f6511b568" => "Withdraw",
    # YieldClaimed(address indexed user, uint256 amount)
    "0xc04825ba3f383b602255d2a13065a68e325c65c9e0ed5d031ea2b06f641873af" => "YieldClaimed",
    # Harvest(uint256 underlyingYield, uint256 rewardBought, uint256 feeTaken, uint256 cumulativeRewardPerShare)
    "0x243f485011fbdc7e8b98333fcacc9182c3142988b75c6a46fafdf874caa88f6a" => "Harvest",
    # FeeUpdated(uint256 newHarvestFee)
    "0x8c4d35e54a3f2ef1134138fd8ea3daee6a3c89e10d2665996babdf70261e2c76" => "FeeUpdated",
    # MinYieldAmountUpdated(uint256 newMinYieldAmount)
    "0xe32eaaba9702d0de31df4f56bacf4810a4332498396bbbb91c679a355c3ad563" => "MinYieldAmountUpdated",
    # HarvestTimePeriodUpdated(uint256 newHarvestTimePeriod)
    "0xde8a3388894e8cb057ce64d3c7cf2133aba58f2d80b2fe7278f857c851572045" => "HarvestTimePeriodUpdated",
    # HarvesterUpdated(address indexed newHarvester, bool isAuthorized)
    "0x594b0a5f4a26f1543bc6c1b2b900c441c0befe57d6b5717e3269c229418bad34" => "HarvesterUpdated",
    # --- ERC20 events (Ern extends ERC20) ---
    # Transfer(address indexed from, address indexed to, uint256 value)
    "0xddf252ad1be2c89b69c2b068fc378daa952ba7f163c4a11628f55a4df523b3ef" => "Transfer",
    # Approval(address indexed owner, address indexed spender, uint256 value)
    "0x8c5be1e5ebec7d5bd14f71427d1e84f3dd0314c0f7b2291e5b200ac8c7c3b925" => "Approval",
    # --- Ownable events ---
    # OwnershipTransferred(address indexed previousOwner, address indexed newOwner)
    "0x8be0079c531659141344cd1fd0a4f28419497f9722a3daafe3b4186f6b6457e0" => "OwnershipTransferred",
    # --- V2 vault events (ErnVaultV2 + RewardStreaming) ---
    # Deposit(address indexed sender, address indexed owner, uint256 assets, uint256 shares) — ERC4626
    "0xdcbc1c05240f31ff3ad067ef1ee35ce4997762752e3a095284754544f4c709d7" => "V2Deposit",
    # Withdraw(address indexed sender, address indexed receiver, address indexed owner, uint256 assets, uint256 shares)
    "0xfbde797d201c681b91056529119e0b02407c7bb96a4a2c75c01fc9667232c8db" => "V2Withdraw",
    # Harvest(uint256 totalYield, uint256 rewardAmount, uint256 protocolFee, uint256 streamDuration)
    # NOTE: Same topic0 as V1 Harvest — disambiguated by contract version in handler
    # TargetsUpdated(uint256[] oldRatios, uint256[] newRatios)
    "0x55927354d21cdef6cfa7f1dcbc07f83d600775a58f47ee11c7abe91df1aac68d" => "TargetsUpdated",
    # FundsMoved(uint256 indexed fromIndex, uint256 indexed toIndex, uint256 amount)
    "0x4dc36ae597f81466d828059e4d9e005577e02a5b38e516b407e355dd7c152845" => "FundsMoved",
    # Rebalanced(uint256[] oldAllocations, uint256[] newAllocations)
    "0xfb0622e1da6c269e725d59af128455ac1987f6cc71e725c8ebe93d52a3196dc1" => "Rebalanced",
    # ProtocolFeeUpdated(uint256 oldFeeBps, uint256 newFeeBps)
    "0xb404cac19fb1cbeff98d325795b08886e3cd8fe8cb1a2f193aac66f13fb239c3" => "ProtocolFeeUpdated",
    # FeeRecipientUpdated(address indexed oldRecipient, address indexed newRecipient)
    "0xaaebcf1bfa00580e41d966056b48521fa9f202645c86d4ddf28113e617c1b1d3" => "FeeRecipientUpdated",
    # GuardrailsUpdated(uint256 maxAllocationPerProvider, uint256 rebalanceCooldown)
    "0xb31e0c1f8ec0894ed7fc973c277f50f38c512683463309dba53cb2214b8b27d4" => "GuardrailsUpdated",
    # RouterApproved(address indexed router)
    "0xd2159962378f1223373209890a07cdef7d5bffc200e0f6b22a2901bb228ca6b1" => "RouterApproved",
    # RouterRevoked(address indexed router)
    "0x88e40ab431c7f7cca0f3b7ba86fa3969fc8294c26f4f38db1eb185095ac474e5" => "RouterRevoked",
    # ProviderPaused(address indexed provider)
    "0xf7e26628e9609f0e0ec8d12172339fb16636acfb7bf2c518bd272c68ff91d8e9" => "ProviderPaused",
    # ProviderUnpaused(address indexed provider)
    "0xbbed122f291bb6b4d9bfc984ed777945889295f5ce2af0136761d1dc916a237b" => "ProviderUnpaused",
    # ProviderEmergencyExited(address indexed provider, uint256 amountRecovered)
    "0x9673ed21a98af0488ab562264f9a5e704d894ee6d1fc3a7f5183bf5099c60962" => "ProviderEmergencyExited",
    # AllocationMarginUpdated(uint256 newMarginBps)
    "0x7b7cc2a34b3012c6f178bed8024056fe7fdf7b808b24ae0960de75301729ca69" => "AllocationMarginUpdated",
    # RewardNotified(uint256 amount, uint256 newRewardRate, uint256 periodFinish)
    "0x56975044acf0792e334503bce63910412bb93d05e71a05d318d554a180143dfe" => "RewardNotified",
    # RewardsClaimed(address indexed user, uint256 amount)
    "0xfc30cddea38e2bf4d6ea7d3f9ed3b6ad7f176419f4963bd81318067a4aee73fe" => "RewardsClaimed",
    # --- OpenZeppelin (ErnVaultV2: AccessControl, UUPS, Initializable) ---
    # RoleGranted(bytes32 indexed role, address indexed account, address indexed sender)
    "0x2f8788117e7eff1d82e926ec794901d17c78024a50270940304540a733656f0d" => "RoleGranted",
    # RoleRevoked(bytes32 indexed role, address indexed account, address indexed sender)
    "0xf6391f5c32d9c69d2a47ea670b442974b53935d1edc7fd64eb21e047a839171b" => "RoleRevoked",
    # Upgraded(address indexed implementation) — UUPS
    "0xbc7cd75a20ee27fd9adebab32041f755214dbc6bffa90cc0225b39da2e5c2d3b" => "Upgraded",
    # Initialized(uint64 version)
    "0xc7f505b2f371ae2175ee4913f4499e1f2633a7b5936321eed1cdaeb6115181d2" => "Initialized"
  }.freeze

  # Store a single event log into the database.
  # Accepts an eth_getLogs-formatted hash (string keys).
  #
  # @param log [Hash] An eth_getLogs log entry with keys: transactionHash, logIndex,
  #   topics, data, blockHash, blockNumber, address, blockTimestamp (optional)
  # @return [ContractEvent, nil] The created or existing event
  def store_event(log)
    topic0 = normalize_topic0(log["topics"]&.first)
    event_name = EVENT_SIGNATURES[topic0] || "Unknown"
    contract_version = contract_version_for(log["address"])

    ContractEvent.find_or_create_by!(
      transaction_hash: log["transactionHash"],
      log_index: log["logIndex"].is_a?(String) ? log["logIndex"].to_i(16) : log["logIndex"].to_i
    ) do |event|
      decoded_args = decode_event_args(event_name, log, contract_version:)
      event.event_name = event_name
      event.block_hash = log["blockHash"]
      event.block_number = log["blockNumber"].is_a?(String) ? log["blockNumber"].to_i(16) : log["blockNumber"].to_i
      event.block_timestamp = decode_timestamp(log["blockTimestamp"])
      event.contract_address = log["address"]&.downcase
      event.args = decoded_args
      event.caller_address = extract_caller_address(event_name, log)
      event.owner_address = extract_owner_address(event_name, decoded_args, event.caller_address)
      event.raw_data = log
    end
  rescue ActiveRecord::RecordNotUnique
    Rails.logger.debug "[ContractEventProcessor] Event already exists: #{log['transactionHash']}"
    nil
  end

  # Store multiple event logs.
  #
  # @param logs [Array<Hash>] Array of eth_getLogs-formatted log entries
  # @return [Array<ContractEvent>] Successfully stored events (nils filtered out)
  def store_events(logs)
    logs.filter_map { |log| store_event(log) }
  end

  # Process all unprocessed events (dispatch to handlers and mark processed).
  # Acquires a row lock on each event and re-checks the processed state to
  # prevent duplicate processing when the poller and webhook race.
  def process_pending_events
    ContractEvent.unprocessed.find_each do |event|
      event.with_lock do
        next if event.processed_at.present?

        process_event(event)
      end
    end
  end

  private

  def process_event(event)
    case event.event_name
    when ContractEvent::DEPOSIT
      handle_deposit(event)
    when ContractEvent::WITHDRAW
      handle_withdraw(event)
    when ContractEvent::YIELD_CLAIMED
      handle_yield_claimed(event)
    when ContractEvent::HARVEST
      handle_harvest(event)
    when ContractEvent::V2_DEPOSIT
      handle_v2_deposit(event)
    when ContractEvent::V2_WITHDRAW
      handle_v2_withdraw(event)
    when ContractEvent::REWARDS_CLAIMED
      handle_rewards_claimed(event)
    when ContractEvent::REWARD_NOTIFIED
      handle_reward_notified(event)
    when ContractEvent::TARGETS_UPDATED, ContractEvent::REBALANCED,
         ContractEvent::PROTOCOL_FEE_UPDATED, ContractEvent::GUARDRAILS_UPDATED,
         ContractEvent::PROVIDER_PAUSED, ContractEvent::PROVIDER_UNPAUSED,
         ContractEvent::PROVIDER_EMERGENCY_EXITED, ContractEvent::ALLOCATION_MARGIN_UPDATED,
         ContractEvent::ROUTER_APPROVED, ContractEvent::ROUTER_REVOKED,
         ContractEvent::FEE_RECIPIENT_UPDATED, ContractEvent::FUNDS_MOVED,
         ContractEvent::ROLE_GRANTED, ContractEvent::ROLE_REVOKED,
         ContractEvent::UPGRADED, ContractEvent::INITIALIZED
      handle_v2_admin_event(event)
    when ContractEvent::TRANSFER, ContractEvent::APPROVAL
      # Vault share ERC20 — indexed for analytics only; no subscribers today
    else
      topic0 = event.raw_data&.dig("topics", 0)
      Rails.logger.info "[ContractEvent] Unhandled event: #{event.event_name} topic0=#{topic0}"
    end

    event.mark_processed!
  rescue StandardError => e
    Rails.logger.error "[ContractEventProcessor] Failed to process event #{event.id}: #{e.message}"
  end

  # --- Event handlers ---

  def handle_deposit(event)
    Rails.logger.info "[ContractEvent] Deposit: user=#{event.args['user']} amount=#{event.args['amount']}"
    publish_event("contract.deposit", contract_event: event, user: event.args["user"], amount: event.args["amount"])
  end

  def handle_withdraw(event)
    Rails.logger.info "[ContractEvent] Withdraw: user=#{event.args['user']} amount=#{event.args['amount']} fee=#{event.args['fee']}"
    publish_event("contract.withdraw", contract_event: event, user: event.args["user"], amount: event.args["amount"], fee: event.args["fee"])
  end

  def handle_yield_claimed(event)
    Rails.logger.info "[ContractEvent] YieldClaimed: user=#{event.args['user']} amount=#{event.args['amount']}"
  end

  def handle_harvest(event)
    contract_version = contract_version_for(event.contract_address)

    if contract_version == 2
      total_yield = event.args["totalYield"] || event.args["underlyingYield"]
      reward_amount = event.args["rewardAmount"] || event.args["rewardBought"]
      protocol_fee = event.args["protocolFee"] || event.args["feeTaken"]
      stream_duration = event.args["streamDuration"] || event.args["cumulativeRewardPerShare"]

      Rails.logger.info "[ContractEvent] Harvest (V2): totalYield=#{total_yield} rewardAmount=#{reward_amount}"
      publish_event(
        "contract.harvest_v2",
        contract_event: event,
        underlying_yield: total_yield,
        reward_bought: reward_amount,
        fee_taken: protocol_fee,
        stream_duration:
      )
      return
    end

    underlying_yield = event.args["underlyingYield"]
    reward_bought = event.args["rewardBought"]
    fee_taken = event.args["feeTaken"]

    Rails.logger.info "[ContractEvent] Harvest: yield=#{underlying_yield} reward=#{reward_bought}"
    publish_event("contract.harvest", contract_event: event, underlying_yield:, reward_bought:, fee_taken:, cumulative_reward_per_share: event.args["cumulativeRewardPerShare"])
  end

  # --- V2 event handlers ---

  def handle_v2_deposit(event)
    Rails.logger.info "[ContractEvent] V2Deposit: sender=#{event.args['sender']} owner=#{event.args['owner']} assets=#{event.args['assets']}"
    publish_event("contract.deposit", contract_event: event, user: event.args["owner"], amount: event.args["assets"])
  end

  def handle_v2_withdraw(event)
    Rails.logger.info "[ContractEvent] V2Withdraw: sender=#{event.args['sender']} owner=#{event.args['owner']} assets=#{event.args['assets']}"
    publish_event("contract.withdraw", contract_event: event, user: event.args["owner"], amount: event.args["assets"])
  end

  # On-chain: RewardStreaming emits RewardsClaimed only when claimed amount > 0;
  # `claimRewards()` with zero accrued emits no log (see _claimRewards).
  def handle_rewards_claimed(event)
    user = event.args["user"]
    amount = event.args["amount"]
    Rails.logger.info "[ContractEvent] RewardsClaimed: user=#{user} amount=#{amount}"
    publish_event("contract.rewards_claimed", contract_event: event, user:, amount:)
  end

  def handle_reward_notified(event)
    Rails.logger.info "[ContractEvent] RewardNotified: amount=#{event.args['amount']} rate=#{event.args['newRewardRate']} finish=#{event.args['periodFinish']}"
  end

  def handle_v2_admin_event(event)
    Rails.logger.info "[ContractEvent] #{event.event_name}: #{event.args.to_json}"

    if event.event_name.in?([ContractEvent::TARGETS_UPDATED, ContractEvent::REBALANCED])
      publish_event("contract.targets_updated", contract_event: event)
    end
  end

  # --- ABI decoding helpers ---

  def extract_caller_address(event_name, log)
    topics = log["topics"] || []
    case event_name
    when "RoleGranted", "RoleRevoked"
      decode_address(topics[3])
    when "Initialized"
      nil
    else
      decode_address(topics[1])
    end
  end

  def decode_event_args(event_name, log, contract_version: nil)
    topics = log["topics"] || []
    data = log["data"] || "0x"

    case event_name
    when "Deposit"
      {
        "user" => decode_address(topics[1]),
        "amount" => decode_uint256(data)
      }
    when "Withdraw"
      decoded = decode_multiple_uint256(data, 2)
      {
        "user" => decode_address(topics[1]),
        "amount" => decoded[0],
        "fee" => decoded[1]
      }
    when "YieldClaimed"
      {
        "user" => decode_address(topics[1]),
        "amount" => decode_uint256(data)
      }
    when "Harvest"
      decoded = decode_multiple_uint256(data, 4)
      if contract_version == 2
        {
          "totalYield" => decoded[0],
          "rewardAmount" => decoded[1],
          "protocolFee" => decoded[2],
          "streamDuration" => decoded[3]
        }
      else
        {
          "underlyingYield" => decoded[0],
          "rewardBought" => decoded[1],
          "feeTaken" => decoded[2],
          "cumulativeRewardPerShare" => decoded[3]
        }
      end
    when "FeeUpdated"
      { "newHarvestFee" => decode_uint256(data) }
    when "MinYieldAmountUpdated"
      { "newMinYieldAmount" => decode_uint256(data) }
    when "HarvestTimePeriodUpdated"
      { "newHarvestTimePeriod" => decode_uint256(data) }
    when "HarvesterUpdated"
      {
        "newHarvester" => decode_address(topics[1]),
        "isAuthorized" => decode_bool(data)
      }
    when "Transfer"
      {
        "from" => decode_address(topics[1]),
        "to" => decode_address(topics[2]),
        "value" => decode_uint256(data)
      }
    when "Approval"
      {
        "owner" => decode_address(topics[1]),
        "spender" => decode_address(topics[2]),
        "value" => decode_uint256(data)
      }
    when "OwnershipTransferred"
      {
        "previousOwner" => decode_address(topics[1]),
        "newOwner" => decode_address(topics[2])
      }
    when "V2Deposit"
      decoded = decode_multiple_uint256(data, 2)
      {
        "sender" => decode_address(topics[1]),
        "owner" => decode_address(topics[2]),
        "assets" => decoded[0],
        "shares" => decoded[1]
      }
    when "V2Withdraw"
      decoded = decode_multiple_uint256(data, 2)
      {
        "sender" => decode_address(topics[1]),
        "receiver" => decode_address(topics[2]),
        "owner" => decode_address(topics[3]),
        "assets" => decoded[0],
        "shares" => decoded[1]
      }
    when "RewardsClaimed"
      {
        "user" => decode_address(topics[1]),
        "amount" => decode_uint256(data)
      }
    when "RewardNotified"
      decoded = decode_multiple_uint256(data, 3)
      {
        "amount" => decoded[0],
        "newRewardRate" => decoded[1],
        "periodFinish" => decoded[2]
      }
    when "TargetsUpdated", "Rebalanced"
      { "raw_data" => data }
    when "FundsMoved"
      {
        "fromIndex" => decode_uint256(topics[1]),
        "toIndex" => decode_uint256(topics[2]),
        "amount" => decode_uint256(data)
      }
    when "ProtocolFeeUpdated"
      decoded = decode_multiple_uint256(data, 2)
      { "oldFeeBps" => decoded[0], "newFeeBps" => decoded[1] }
    when "FeeRecipientUpdated"
      {
        "oldRecipient" => decode_address(topics[1]),
        "newRecipient" => decode_address(topics[2])
      }
    when "GuardrailsUpdated"
      decoded = decode_multiple_uint256(data, 2)
      { "maxAllocationPerProvider" => decoded[0], "rebalanceCooldown" => decoded[1] }
    when "RouterApproved"
      { "router" => decode_address(topics[1]) }
    when "RouterRevoked"
      { "router" => decode_address(topics[1]) }
    when "ProviderPaused"
      { "provider" => decode_address(topics[1]) }
    when "ProviderUnpaused"
      { "provider" => decode_address(topics[1]) }
    when "ProviderEmergencyExited"
      {
        "provider" => decode_address(topics[1]),
        "amountRecovered" => decode_uint256(data)
      }
    when "AllocationMarginUpdated"
      { "newMarginBps" => decode_uint256(data) }
    when "RoleGranted", "RoleRevoked"
      {
        "role" => topics[1]&.downcase,
        "account" => decode_address(topics[2]),
        "sender" => decode_address(topics[3])
      }
    when "Upgraded"
      { "implementation" => decode_address(topics[1]) }
    when "Initialized"
      { "version" => decode_uint256(data) }
    else
      { "raw_topics" => topics, "raw_data" => data }
    end
  end

  def decode_address(hex)
    return nil unless hex

    "0x#{hex[-40..].downcase}"
  end

  def decode_uint256(hex)
    return nil unless hex && hex != "0x"

    hex.to_i(16).to_s
  end

  def decode_multiple_uint256(hex, count)
    return Array.new(count, "0") unless hex && hex != "0x"

    data = hex.delete_prefix("0x")
    expected_length = count * 64

    if data.length < expected_length
      Rails.logger.warn(
        "[ContractEventProcessor] decode_multiple_uint256: data too short — " \
        "hex=#{hex}, expected_length=#{expected_length}, actual_length=#{data.length}, count=#{count}"
      )
    end

    (0...count).map do |i|
      chunk = data[i * 64, 64]
      chunk ? chunk.to_i(16).to_s : "0"
    end
  end

  def decode_bool(hex)
    return nil unless hex && hex != "0x"

    hex.to_i(16) != 0
  end

  def decode_timestamp(value)
    return nil unless value

    case value
    when String
      return nil if value == "0x"
      Time.at(value.to_i(16)).utc
    when Integer
      Time.at(value).utc
    end
  end

  def extract_owner_address(event_name, decoded_args, caller_address)
    case event_name
    when ContractEvent::DEPOSIT, ContractEvent::WITHDRAW, ContractEvent::YIELD_CLAIMED
      decoded_args["user"] || caller_address
    when ContractEvent::V2_DEPOSIT, ContractEvent::V2_WITHDRAW
      decoded_args["owner"] || caller_address
    when ContractEvent::REWARDS_CLAIMED
      decoded_args["user"] || caller_address
    else
      caller_address
    end&.downcase
  end

  def contract_version_for(contract_address)
    contract = Contract.find_by_address(contract_address)
    contract&.contract_version
  end

  def normalize_topic0(topic)
    return nil if topic.nil?

    s = topic.to_s.strip.downcase
    return nil if s.empty?

    s.start_with?("0x") ? s : "0x#{s}"
  end
end
