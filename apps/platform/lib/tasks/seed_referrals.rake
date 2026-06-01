# frozen_string_literal: true

namespace :dev do
  desc "Seed referral data for the connected wallet (development only)"
  task seed_referrals: :environment do
    abort "This task is for development only!" unless Rails.env.development?

    # Find your wallet — prefer address from ENV, fall back to most recently created with a session
    your_wallet = if ENV["WALLET_ADDRESS"]
      Wallet.find_by_address(ENV["WALLET_ADDRESS"])
    else
      Wallet.where.not(last_connect_at: nil).order(last_connect_at: :desc).first || Wallet.order(:id).first
    end
    abort "No wallet found. Connect your wallet first, then run this task." unless your_wallet

    puts "Seeding referral data for wallet #{your_wallet.address} (#{your_wallet.referral_code})..."

    # Create fake referred wallets + referrals
    referred_data = [
      { status: :active, deposited_ago: 5.months, yield_amount: 12_845_00 },
      { status: :active, deposited_ago: 4.months, yield_amount: 8_921_00 },
      { status: :active, deposited_ago: 3.months, yield_amount: 4_512_00 },
      { status: :active, deposited_ago: 2.months, yield_amount: 2_150_00 },
      { status: :active, deposited_ago: 1.month,  yield_amount: 980_00 },
      { status: :pending },
      { status: :pending },
      { status: :expired, deposited_ago: 14.months, yield_amount: 21_500_00 }
    ]

    allocation = RewardAllocation.create!(
      total_amount: "0",
      allocations_count: 1,
      status: "confirmed",
      confirmed_at: 1.week.ago,
      transaction_hash: "0x#{SecureRandom.hex(32)}"
    )

    total_rewards = 0

    referred_data.each_with_index do |data, i|
      addr = "0x#{SecureRandom.hex(20)}"
      referred_wallet = Wallet.create!(address: addr)

      referral = Referral.create!(
        wallet: referred_wallet,
        referred_by_wallet: your_wallet,
        referral_code: referred_wallet.referral_code,
        locked: data[:status] != :pending,
        created_at: (data[:deposited_ago] || 1.month).ago - 3.days
      )

      if data[:status] != :pending
        deposit_time = data[:deposited_ago].ago
        referred_wallet.update!(
          locked_to_referral: referral,
          locked_to_referral_at: deposit_time
        )

        if data[:yield_amount]
          reward_amount = (data[:yield_amount] * 0.1).to_i # 10% of yield
          ReferralReward.create!(
            referrer_wallet: your_wallet,
            referred_wallet: referred_wallet,
            amount: reward_amount.to_s,
            reward_allocation: allocation
          )
          total_rewards += reward_amount
        end
      end

      puts "  Created referral ##{i + 1}: #{addr[0..7]}... (#{data[:status]})"
    end

    # Create one unallocated (pending) reward
    pending_wallet = Wallet.create!(address: "0x#{SecureRandom.hex(20)}")
    pending_referral = Referral.create!(
      wallet: pending_wallet,
      referred_by_wallet: your_wallet,
      referral_code: pending_wallet.referral_code,
      locked: true,
      created_at: 2.weeks.ago
    )
    pending_wallet.update!(locked_to_referral: pending_referral, locked_to_referral_at: 10.days.ago)
    ReferralReward.create!(
      referrer_wallet: your_wallet,
      referred_wallet: pending_wallet,
      amount: "12450" # unallocated = pending
    )
    puts "  Created pending reward (unallocated)"

    # Update allocation total
    allocation.update!(total_amount: total_rewards.to_s)

    puts "\nDone! Seeded #{referred_data.length + 1} referrals for #{your_wallet.referral_code}."
    puts "Reload http://localhost:3000/share to see the data."
  end

  desc "Remove seeded referral data (development only)"
  task clear_referrals: :environment do
    abort "This task is for development only!" unless Rails.env.development?

    your_wallet = Wallet.order(last_connect_at: :desc).first
    abort "No wallet found." unless your_wallet

    # Find wallets that were referred by yours
    referred_referrals = Referral.where(referred_by_wallet: your_wallet)
    referred_wallet_ids = referred_referrals.pluck(:wallet_id)

    ReferralReward.where(referrer_wallet: your_wallet).delete_all
    referred_referrals.delete_all
    Wallet.where(id: referred_wallet_ids).where.not(id: your_wallet.id).delete_all

    # Clean up orphaned allocations
    RewardAllocation.left_joins(:referral_rewards).where(referral_rewards: { id: nil }).delete_all

    puts "Cleared referral data for #{your_wallet.referral_code}."
  end
end
