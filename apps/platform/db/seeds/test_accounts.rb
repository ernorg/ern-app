# frozen_string_literal: true

# Seeds deterministic test accounts/wallet activity
# used in security assessment tests.

require "digest"

app_real_env = ENV["APP_REAL_ENV"]&.downcase
allowed_render_envs = %w[development test staging].freeze

unless app_real_env.nil? || allowed_render_envs.include?(app_real_env)
  puts "Skipping test account seeds outside development/test environments."
  return
end

puts "🌱 Seeding test accounts..."

Role.find_or_create_by!(name: Role::ADMIN) { |role| role.description = "Admin access" }
Role.find_or_create_by!(name: Role::MEMBER) { |role| role.description = "Member access" }
Role.find_or_create_by!(name: Role::DEPLOYER) { |role| role.description = "Contract deployer access" }

admin_user = User.find_or_create_by!(email: "kairosecadmin@ern.app")
admin_user.add_role(Role::ADMIN)

member_user = User.find_or_create_by!(email: "kairosecmember@ern.app")
member_user.add_role(Role::MEMBER)

wallet_specs = [
  {
    address: "0x70997970c51812dc3a010c7d01b50e0d17dc79c8",
    deposits: 3,
    withdraws: 3,
    claims: 2
  },
  {
    address: "0x3c44cdddb6a900fa2b585dd299e03d12fa4293bc",
    deposits: 1,
    withdraws: 1,
    claims: 1
  }
].freeze

contract_address = Contract.addresses.first || "0x0000000000000000000000000000000000000001"

def deterministic_hash(*parts)
  "0x#{Digest::SHA256.hexdigest(parts.join(":"))}"
end

def create_event!(wallet_address:, contract_address:, event_name:, sequence_number:, amount_base:, fee_base: nil)
  transaction_hash = deterministic_hash(wallet_address, event_name, sequence_number)
  block_hash = deterministic_hash("block", wallet_address, event_name, sequence_number)
  log_index = sequence_number
  block_number = 9_000_000 + sequence_number
  block_timestamp = Time.current - sequence_number.minutes

  args = {
    "user" => wallet_address,
    "amount" => (amount_base + sequence_number * 100_000).to_s
  }

  args["fee"] = (fee_base + sequence_number * 10_000).to_s if fee_base

  ContractEvent.find_or_create_by!(transaction_hash:, log_index:) do |event|
    event.event_name = event_name
    event.block_hash = block_hash
    event.block_number = block_number
    event.block_timestamp = block_timestamp
    event.contract_address = contract_address
    event.caller_address = wallet_address
    event.args = args
  end
end

total_events_created = 0
global_sequence = 0

wallet_specs.each do |wallet_spec|
  wallet = Wallet.find_or_create_by!(address: wallet_spec[:address].downcase)

  wallet_spec[:deposits].times do
    create_event!(
      wallet_address: wallet.address,
      contract_address:,
      event_name: ContractEvent::DEPOSIT,
      sequence_number: global_sequence,
      amount_base: 1_000_000
    )
    global_sequence += 1
    total_events_created += 1
  end

  wallet_spec[:withdraws].times do
    create_event!(
      wallet_address: wallet.address,
      contract_address:,
      event_name: ContractEvent::WITHDRAW,
      sequence_number: global_sequence,
      amount_base: 500_000,
      fee_base: 5_000
    )
    global_sequence += 1
    total_events_created += 1
  end

  wallet_spec[:claims].times do
    create_event!(
      wallet_address: wallet.address,
      contract_address:,
      event_name: ContractEvent::YIELD_CLAIMED,
      sequence_number: global_sequence,
      amount_base: 10_000
    )
    global_sequence += 1
    total_events_created += 1
  end
end

puts "  ✅ Users: #{User.where(email: %w[kairosecadmin@ern.app kairosecmember@ern.app]).count}"
puts "  ✅ Wallets: #{Wallet.where(address: wallet_specs.map { |spec| spec[:address] }).count}"
puts "  ✅ Events processed: #{total_events_created}"
