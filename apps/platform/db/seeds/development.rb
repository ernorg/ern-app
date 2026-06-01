# frozen_string_literal: true

# Development-only seed data for referrals and referral rewards.
# Loaded from db/seeds.rb only when Rails.env.development?

puts "🌱 Seeding development referral data..."

referrer_wallet_address = "0x04AA089e6F2bfa812957Be5F7223C987972523DE"
referred_wallet_address = "0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266"

referrer_wallet = Wallet.find_or_create_by!(address: referrer_wallet_address.downcase)
referred_wallet = Wallet.find_or_create_by!(address: referred_wallet_address.downcase)

# Create referrals: the referred wallet was referred by the referrer
Referral.find_or_create_by!(wallet: referrer_wallet) do |r|
  r.referral_code = referrer_wallet.referral_code
end

Referral.find_or_create_by!(wallet: referred_wallet) do |r|
  r.referral_code = referred_wallet.referral_code
  r.referred_by_wallet = referrer_wallet
  r.locked = true
end

# Create harvests to attach referral rewards to
contract = Contract.first
unless contract
  puts "  ⚠️  No contracts found — skipping referral rewards (run base seeds first)"
  return
end

harvests = 3.times.map do |i|
  tx_hash = "0x" + SecureRandom.hex(32)
  block_hash = "0x" + SecureRandom.hex(32)

  Harvest.find_or_create_by!(transaction_hash: tx_hash) do |h|
    h.block_hash = block_hash
    h.block_number = 1_000_000 + i
    h.block_timestamp = (3 - i).days.ago
    h.contract_address = contract.address
    h.underlying_yield = (100_000_000 + rand(50_000_000)).to_s
    h.reward_bought = (50_000 + rand(10_000)).to_s
    h.fee_taken = (5_000 + rand(1_000)).to_s
    h.cumulative_reward_per_share = (1_000_000_000 + rand(500_000_000)).to_s
    h.total_supply = (500_000_000_000 + rand(100_000_000_000)).to_s
  end
end

# Create referral rewards: for each harvest, the referrer earns a reward from the referred wallet
reward_count = 0
harvests.each do |harvest|
  amount = (1_000 + rand(5_000)).to_s

  ReferralReward.find_or_create_by!(
    referrer_wallet: referrer_wallet,
    harvest:,
    referred_wallet:
  ) do |rr|
    rr.amount = amount
  end
  reward_count += 1
end

# Create one confirmed reward allocation with some of the referral rewards
unallocated_rewards = ReferralReward.unallocated.where(referrer_wallet:)
if unallocated_rewards.any?
  total = unallocated_rewards.sum(&:amount_int).to_s
  allocation = RewardAllocation.create!(
    status: "confirmed",
    total_amount: total,
    allocations_count: unallocated_rewards.count,
    allocations_data: {
      referrer_wallet.address => total
    },
    transaction_hash: "0x" + SecureRandom.hex(32),
    submitted_at: 1.day.ago,
    confirmed_at: 1.day.ago
  )
  unallocated_rewards.update_all(reward_allocation_id: allocation.id)
end

puts "  ✅ Created #{Referral.count} referrals"
puts "  ✅ Created #{reward_count} referral rewards across #{harvests.size} harvests"
puts "  ✅ Created #{RewardAllocation.count} reward allocation(s)"
