# This file should ensure the existence of records required to run the application in every environment (production,
# development, test). The code here should be idempotent so that it can be executed at any point in every environment.
# The data can then be loaded with the bin/rails db:seed command (or created alongside the database with db:setup).


puts "🌱 Seeding base data..."

# Blockchain settings
explorer_url_base = Config.find_or_initialize_by(name: "explorer_url_base")
explorer_url_base.value ||= "https://etherscan.io"
explorer_url_base.description ||= "Base URL for blockchain explorer links"
explorer_url_base.tag ||= "blockchain"
explorer_url_base.save!

chain_id = Config.find_or_initialize_by(name: "chain_id")
chain_id.value ||= "31337"
chain_id.description ||= "Chain ID for the blockchain network"
chain_id.tag ||= "blockchain"
chain_id.save!

eth_rpc_url = Config.find_or_initialize_by(name: "eth_rpc_url")
eth_rpc_url.value ||= "http://localhost:8545"
eth_rpc_url.description ||= "Ethereum RPC URL for blockchain queries (can also be set via ETH_RPC_URL env var)"
eth_rpc_url.tag ||= "blockchain"
eth_rpc_url.save!

harvest_interval_hours = Config.find_or_initialize_by(name: "harvest_interval_hours")
harvest_interval_hours.value ||= "6"
harvest_interval_hours.description ||= "Minimum hours between harvest attempts for each contract"
harvest_interval_hours.tag ||= "blockchain"
harvest_interval_hours.save!

confirmation_blocks = Config.find_or_initialize_by(name: "confirmation_blocks")
confirmation_blocks.value ||= "1"
confirmation_blocks.description ||= "Number of block confirmations required before processing events (prevents reorgs)"
confirmation_blocks.tag ||= "blockchain"
confirmation_blocks.save!

event_poller_interval_minutes = Config.find_or_initialize_by(name: "event_poller_interval_minutes")
event_poller_interval_minutes.value ||= "0"
event_poller_interval_minutes.description ||= "Interval in minutes between contract event polling dispatches"
event_poller_interval_minutes.tag ||= "blockchain"
event_poller_interval_minutes.save!

max_eth_get_logs_blocks = Config.find_or_initialize_by(name: "max_eth_get_logs_blocks")
max_eth_get_logs_blocks.value ||= "10"
max_eth_get_logs_blocks.description ||= "Maximum number of blocks to request per eth_getLogs RPC call"
max_eth_get_logs_blocks.tag ||= "blockchain"
max_eth_get_logs_blocks.save!

event_poller_sleep_seconds = Config.find_or_initialize_by(name: "event_poller_sleep_seconds")
event_poller_sleep_seconds.value ||= "1"
event_poller_sleep_seconds.description ||= "Seconds to sleep between each chunk of blocks fetched during event polling"
event_poller_sleep_seconds.tag ||= "blockchain"
event_poller_sleep_seconds.save!

event_poller_rpc_url = Config.find_or_initialize_by(name: "event_poller_rpc_url")
event_poller_rpc_url.value ||= "http://localhost:8545"
event_poller_rpc_url.description ||= "Dedicated RPC URL for the event poller job (falls back to eth_rpc_url if blank)"
event_poller_rpc_url.tag ||= "blockchain"
event_poller_rpc_url.save!

# Referral settings
referral_cookie_max_age_in_days = Config.find_or_initialize_by(name: "referral_cookie_max_age_in_days")
referral_cookie_max_age_in_days.value ||= "30"
referral_cookie_max_age_in_days.description ||= "Number of days the referral tracking cookie remains valid after a user clicks a referral link"
referral_cookie_max_age_in_days.tag ||= "referrals"
referral_cookie_max_age_in_days.save!

referral_reward_percentage_bps = Config.find_or_initialize_by(name: "referral_reward_percentage_bps")
referral_reward_percentage_bps.value ||= "1000"
referral_reward_percentage_bps.description ||= "Referral reward percentage in basis points (1000 = 10%)"
referral_reward_percentage_bps.tag ||= "referrals"
referral_reward_percentage_bps.save!

referral_expiry_months = Config.find_or_initialize_by(name: "referral_expiry_months")
referral_expiry_months.value ||= "12"
referral_expiry_months.description ||= "Number of months after first deposit before referral rewards stop being earned"
referral_expiry_months.tag ||= "referrals"
referral_expiry_months.save!

require_referrer_deposit = Config.find_or_initialize_by(name: "require_referrer_deposit")
require_referrer_deposit.value ||= "false"
require_referrer_deposit.description ||= "Require referrer to have made a deposit before their referral links are valid"
require_referrer_deposit.possible_values ||= %w[true false]
require_referrer_deposit.tag ||= "referrals"
require_referrer_deposit.save!

# Contracts (deterministic Anvil addresses from Dev scripts)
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
#
[
  {
    name: "ernUSDC",
    address: "0x4ed7c70f96b99c776995fb64377f0d4ab3b0e1c1",
    underlying_asset: "USDC",
    contract_version: 1,
    decimals: 6,
    start_block: 0
  },
  {
    name: "ernUSDT",
    address: "0x322813fd9a801c5507c9de605d63cea4f2ce6c44",
    underlying_asset: "USDT",
    contract_version: 1,
    decimals: 6,
    start_block: 0
  },
  {
    name: "ernUSDCV2",
    address: "0x2279B7A0a67DB372996a5FaB50D91eAA73d2eBe6",
    underlying_asset: "USDC",
    contract_version: 2,
    decimals: 6,
    start_block: 0
  },
  {
    name: "ernUSDTV2",
    address: "0x0B306BF915C4d645ff596e518fAf3F9669b97016",
    underlying_asset: "USDT",
    contract_version: 2,
    decimals: 6,
    start_block: 0
  }
].each do |attrs|
  contract = Contract.find_or_initialize_by(name: attrs[:name])
  next if contract.persisted? && contract.address.present?

  contract.assign_attributes(attrs)
  contract.save!
end

# Turnstile verification (stored in Config as it's a global setting)
turnstile_enabled = Config.find_or_initialize_by(name: "turnstile_enabled")
turnstile_enabled.value ||= Rails.env.production? ? "true" : "false"
turnstile_enabled.description ||= "Enable Cloudflare Turnstile verification for wallet creation"
turnstile_enabled.possible_values ||= %w[true false]
turnstile_enabled.tag ||= "security"
turnstile_enabled.save!

# Exchange price cache TTL (stored in Config as it's a global setting)
exchange_price_cache_ttl = Config.find_or_initialize_by(name: "exchange_price_cache_ttl_in_seconds")
exchange_price_cache_ttl.value ||= "60"
exchange_price_cache_ttl.description ||= "Time to live for the exchange price cache in seconds"
exchange_price_cache_ttl.tag ||= "cache"
exchange_price_cache_ttl.save!

# Referral reward percentage (in basis points)
referral_reward_percentage_bps = Config.find_or_initialize_by(name: "referral_reward_percentage_bps")
referral_reward_percentage_bps.value ||= "1000"
referral_reward_percentage_bps.description ||= "Referral reward percentage in basis points (1000 = 10%)"
referral_reward_percentage_bps.tag ||= "referrals"
referral_reward_percentage_bps.save!

# RewardsDistributor contract address
rewards_distributor_address = Config.find_or_initialize_by(name: "rewards_distributor_address")
rewards_distributor_address.value ||= "0x0000000000000000000000000000000000000000"
rewards_distributor_address.description ||= "Address of the RewardsDistributor contract for on-chain reward allocations"
rewards_distributor_address.tag ||= "contracts"
rewards_distributor_address.save!

# Reward token address (e.g., WBTC)
reward_token_address = Config.find_or_initialize_by(name: "reward_token_address")
reward_token_address.value ||= "0x0000000000000000000000000000000000000000"
reward_token_address.description ||= "Address of the reward token (e.g., WBTC) distributed via RewardsDistributor"
reward_token_address.tag ||= "contracts"
reward_token_address.save!

# RewardsDistributor start block for event syncing
rewards_distributor_start_block = Config.find_or_initialize_by(name: "rewards_distributor_start_block")
rewards_distributor_start_block.value ||= "0"
rewards_distributor_start_block.description ||= "Block number to start syncing RewardsDistributor events from"
rewards_distributor_start_block.tag ||= "contracts"
rewards_distributor_start_block.save!

# Minimum interval between reward allocations (in hours)
reward_allocation_min_interval_hours = Config.find_or_initialize_by(name: "reward_allocation_min_interval_hours")
reward_allocation_min_interval_hours.value ||= "168"
reward_allocation_min_interval_hours.description ||= "Minimum hours between on-chain reward allocations (168 = 7 days)"
reward_allocation_min_interval_hours.tag ||= "referrals"
reward_allocation_min_interval_hours.save!

# Yield fee percentage (subtracted from displayed APY)
yield_fee_percentage = Config.find_or_initialize_by(name: "yield_fee_percentage")
yield_fee_percentage.value ||= "10"
yield_fee_percentage.description ||= "Fee percentage subtracted from displayed yield APY (10 = 10%)"
yield_fee_percentage.tag ||= "yield"
yield_fee_percentage.save!

# Swaps feature flag (Buy/Sell + Bridge combined page)
ramp_swaps_enabled = Config.find_or_initialize_by(name: "ramp_swaps_enabled")
ramp_swaps_enabled.value ||= "true"
ramp_swaps_enabled.description ||= "Enable the Swaps page combining Buy/Sell and Bridge features"
ramp_swaps_enabled.possible_values ||= %w[true false]
ramp_swaps_enabled.tag ||= "feature_flags"
ramp_swaps_enabled.save!

ramp_buy_enabled = Config.find_or_initialize_by(name: "ramp_buy_enabled")
ramp_buy_enabled.value ||= "true"
ramp_buy_enabled.description ||= "Show the Buy tab on the Swaps page"
ramp_buy_enabled.possible_values ||= %w[true false]
ramp_buy_enabled.tag ||= "feature_flags"
ramp_buy_enabled.save!

ramp_sell_enabled = Config.find_or_initialize_by(name: "ramp_sell_enabled")
ramp_sell_enabled.value ||= "false"
ramp_sell_enabled.description ||= "Show the Sell tab on the Swaps page"
ramp_sell_enabled.possible_values ||= %w[true false]
ramp_sell_enabled.tag ||= "feature_flags"
ramp_sell_enabled.save!

bridge_enabled = Config.find_or_initialize_by(name: "bridge_enabled")
bridge_enabled.value ||= "true"
bridge_enabled.description ||= "Show the Bridge tab on the Swaps page"
bridge_enabled.possible_values ||= %w[true false]
bridge_enabled.tag ||= "feature_flags"
bridge_enabled.save!

# Locale switcher visibility
locale_switcher_enabled = Config.find_or_initialize_by(name: "locale_switcher_enabled")
locale_switcher_enabled.value ||= "false"
locale_switcher_enabled.description ||= "Show the language switcher dropdown in the app header"
locale_switcher_enabled.possible_values ||= %w[true false]
locale_switcher_enabled.tag ||= "ui"
locale_switcher_enabled.save!

# Telegram alert delivery toggle
alerts_telegram_enabled = Config.find_or_initialize_by(name: "alerts_telegram_enabled")
alerts_telegram_enabled.value ||= "false"
alerts_telegram_enabled.description ||= "Enable Telegram alert delivery for subscribed users"
alerts_telegram_enabled.possible_values ||= %w[true false]
alerts_telegram_enabled.tag ||= "alerts"
alerts_telegram_enabled.save!

# Telegram integration sync cache TTL (in hours)
alerts_telegram_sync_ttl_hours = Config.find_or_initialize_by(name: "alerts_telegram_sync_ttl_hours")
alerts_telegram_sync_ttl_hours.value ||= "168"
alerts_telegram_sync_ttl_hours.description ||= "How long to reuse cached Telegram linkage before re-syncing from Tools API"
alerts_telegram_sync_ttl_hours.tag ||= "alerts"
alerts_telegram_sync_ttl_hours.save!

# Optional Telegram channel chat id for broadcast alerts
alerts_telegram_channel_id = Config.find_or_initialize_by(name: "alerts_telegram_channel_id")
alerts_telegram_channel_id.value ||= "-1003810634631"
alerts_telegram_channel_id.description ||= "Telegram channel/supergroup chat id for broadcast alerts (empty = per-user DM delivery)"
alerts_telegram_channel_id.tag ||= "alerts"
alerts_telegram_channel_id.save!

# Frontend V2 feature flag
frontend_v2 = Config.find_or_initialize_by(name: "frontend_v2")
frontend_v2.value ||= "true"
frontend_v2.description ||= "Enable V2 frontend features (portfolio page, multi-vault UI)"
frontend_v2.possible_values ||= %w[true false]
frontend_v2.tag ||= "ui"
frontend_v2.save!

# Transaction history pagination
tx_history_page_size = Config.find_or_initialize_by(name: "tx_history_page_size")
tx_history_page_size.value ||= "10"
tx_history_page_size.description ||= "Number of transactions visible per page in transaction history"
tx_history_page_size.tag ||= "ui"
tx_history_page_size.save!

# Roles
Role.find_or_create_by!(name: Role::ADMIN) { |r| r.description = "Admin access" }
Role.find_or_create_by!(name: Role::MEMBER) { |r| r.description = "Member access" }
Role.find_or_create_by!(name: Role::COPYWRITER) { |r| r.description = "Copywriter access" }
Role.find_or_create_by!(name: Role::DEPLOYER) { |r| r.description = "Contract deployer access" }

# Default admin user
diogo_user = User.find_or_create_by!(email: "diogo@ern.app")
diogo_user.add_role(Role::ADMIN)
diogo_user.add_role(Role::DEPLOYER)

tiago_user = User.find_or_create_by!(email: "tiago@ern.app")
tiago_user.add_role(Role::ADMIN)

henrique_user = User.find_or_create_by!(email: "henrique@ern.app")
henrique_user.add_role(Role::ADMIN)

puts "  ✅ Seeded #{Config.count} configs, #{Contract.count} contracts, #{Role.count} roles, #{User.count} users"

load Rails.root.join("db/seeds/development.rb") if Rails.env.development?
