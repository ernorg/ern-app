# frozen_string_literal: true

# == Schema Information
#
# Table name: contract_events
# Database name: primary
#
#  id               :bigint           not null, primary key
#  args             :jsonb
#  block_hash       :string           not null
#  block_number     :bigint           not null
#  block_timestamp  :datetime
#  caller_address   :string
#  contract_address :string           not null
#  event_name       :string           not null
#  log_index        :integer          not null
#  owner_address    :string
#  processed_at     :datetime
#  raw_data         :jsonb
#  transaction_hash :string           not null
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#
# Indexes
#
#  index_contract_events_on_block_number                    (block_number)
#  index_contract_events_on_block_timestamp                 (block_timestamp)
#  index_contract_events_on_contract_address                (contract_address)
#  index_contract_events_on_contract_event_caller           (contract_address,event_name,caller_address)
#  index_contract_events_on_event_name                      (event_name)
#  index_contract_events_on_lower_caller_address            (lower((caller_address)::text))
#  index_contract_events_on_lower_owner_address             (lower((owner_address)::text))
#  index_contract_events_on_processed_at                    (processed_at)
#  index_contract_events_on_transaction_hash_and_log_index  (transaction_hash,log_index) UNIQUE
#
class ContractEvent < ApplicationRecord
  has_one :harvest, dependent: :nullify
  has_one :claim, dependent: :nullify
  has_many :alert_deliveries, dependent: :destroy

  validates :event_name, presence: true
  validates :transaction_hash, presence: true
  validates :block_hash, presence: true
  validates :block_number, presence: true
  validates :log_index, presence: true
  validates :contract_address, presence: true
  validates :transaction_hash, uniqueness: { scope: :log_index }

  scope :unprocessed, -> { where(processed_at: nil) }
  scope :processed, -> { where.not(processed_at: nil) }
  scope :by_event, ->(name) { where(event_name: name) }
  scope :recent, -> { order(block_number: :desc, log_index: :desc) }
  scope :deposits, -> { where(event_name: DEPOSIT_EVENTS) }
  scope :withdrawals, -> { where(event_name: WITHDRAW_EVENTS) }
  scope :yield_claimed, -> { by_event(YIELD_CLAIMED) }
  scope :harvests, -> { by_event(HARVEST) }

  # Event name constants matching Ern.sol events
  DEPOSIT = "Deposit"
  WITHDRAW = "Withdraw"
  YIELD_CLAIMED = "YieldClaimed"
  HARVEST = "Harvest"
  FEE_UPDATED = "FeeUpdated"
  MIN_YIELD_AMOUNT_UPDATED = "MinYieldAmountUpdated"
  HARVEST_TIME_PERIOD_UPDATED = "HarvestTimePeriodUpdated"
  HARVESTER_UPDATED = "HarvesterUpdated"

  # ERC20 events (Ern extends ERC20)
  TRANSFER = "Transfer"
  APPROVAL = "Approval"

  # Ownable events
  OWNERSHIP_TRANSFERRED = "OwnershipTransferred"

  # V2 vault events (ErnVaultV2 + RewardStreaming)
  V2_DEPOSIT = "V2Deposit"
  V2_WITHDRAW = "V2Withdraw"
  TARGETS_UPDATED = "TargetsUpdated"
  FUNDS_MOVED = "FundsMoved"
  REBALANCED = "Rebalanced"
  PROTOCOL_FEE_UPDATED = "ProtocolFeeUpdated"
  FEE_RECIPIENT_UPDATED = "FeeRecipientUpdated"
  GUARDRAILS_UPDATED = "GuardrailsUpdated"
  ROUTER_APPROVED = "RouterApproved"
  ROUTER_REVOKED = "RouterRevoked"
  PROVIDER_PAUSED = "ProviderPaused"
  PROVIDER_UNPAUSED = "ProviderUnpaused"
  PROVIDER_EMERGENCY_EXITED = "ProviderEmergencyExited"
  ALLOCATION_MARGIN_UPDATED = "AllocationMarginUpdated"
  REWARD_NOTIFIED = "RewardNotified"
  REWARDS_CLAIMED = "RewardsClaimed"

  # OpenZeppelin (AccessControl / UUPS / Initializable) — common on ErnVaultV2 proxy
  ROLE_GRANTED = "RoleGranted"
  ROLE_REVOKED = "RoleRevoked"
  UPGRADED = "Upgraded"
  INITIALIZED = "Initialized"

  DEPOSIT_EVENTS = [ DEPOSIT, V2_DEPOSIT ].freeze
  WITHDRAW_EVENTS = [ WITHDRAW, V2_WITHDRAW ].freeze
  DEPOSIT_WITHDRAW_EVENTS = (DEPOSIT_EVENTS + WITHDRAW_EVENTS).freeze

  ALL_EVENTS = [
    DEPOSIT,
    WITHDRAW,
    YIELD_CLAIMED,
    HARVEST,
    FEE_UPDATED,
    MIN_YIELD_AMOUNT_UPDATED,
    HARVEST_TIME_PERIOD_UPDATED,
    HARVESTER_UPDATED,
    TRANSFER,
    APPROVAL,
    OWNERSHIP_TRANSFERRED,
    V2_DEPOSIT,
    V2_WITHDRAW,
    TARGETS_UPDATED,
    FUNDS_MOVED,
    REBALANCED,
    PROTOCOL_FEE_UPDATED,
    FEE_RECIPIENT_UPDATED,
    GUARDRAILS_UPDATED,
    ROUTER_APPROVED,
    ROUTER_REVOKED,
    PROVIDER_PAUSED,
    PROVIDER_UNPAUSED,
    PROVIDER_EMERGENCY_EXITED,
    ALLOCATION_MARGIN_UPDATED,
    REWARD_NOTIFIED,
    REWARDS_CLAIMED,
    ROLE_GRANTED,
    ROLE_REVOKED,
    UPGRADED,
    INITIALIZED
  ].freeze

  def mark_processed!
    update!(processed_at: Time.current)
  end

  def self.deposit_event_name?(event_name)
    DEPOSIT_EVENTS.include?(event_name)
  end

  def self.withdraw_event_name?(event_name)
    WITHDRAW_EVENTS.include?(event_name)
  end

  # Helper to access typed args
  def user
    args["user"]
  end

  def amount
    case event_name
    when V2_DEPOSIT, V2_WITHDRAW
      args["assets"]&.to_i
    when TRANSFER, APPROVAL
      args["value"]&.to_i
    else
      args["amount"]&.to_i
    end
  end
end
