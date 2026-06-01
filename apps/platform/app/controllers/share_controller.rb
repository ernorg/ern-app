# frozen_string_literal: true

class ShareController < InertiaController
  DISTRIBUTION_DAY = 0 # Sunday

  def index
    reward_rate = reward_rate_percentage
    set_page_meta(
      title: "#{I18n.t("pages.share_to_earn.meta_title")} – #{site_config[:name]}",
      description: I18n.t("pages.share_to_earn.meta_description", rate: reward_rate)
    )

    render_with_translations "share-to-earn",
      props: {
        referral_stats: current_wallet ? referral_stats_for(current_wallet) : nil,
        referrals: current_wallet ? referrals_for(current_wallet) : [],
        allocation_transactions: current_wallet ? allocation_transactions_for(current_wallet) : [],
        next_distribution_date: next_distribution_date&.iso8601,
        referral_cookie_max_age_in_days: Referral.cookie_max_age.in_days.to_i,
        txHistoryPageSize: Config.get_int("tx_history_page_size", default: 10)
      },
      translations: {
        page: translations_for("pages.share_to_earn"),
        components: {
          how_it_works: translations_for("components.how_it_works"),
          referral_link: translations_for("components.referral_link"),
          referral_stats: translations_for("components.referral_stats"),
          referral_history: translations_for("components.referral_history"),
          referral_withdraw: translations_for("components.referral_withdraw"),
          referral_transactions: translations_for("components.referral_transactions")
        }
      }
  end

  private

  def reward_rate_percentage
    # Convert bps to percentage (1000 bps = 10%)
    Config.get_int("referral_reward_percentage_bps", default: 1000) / 100.0
  end

  def referral_stats_for(wallet)
    # 1. Total referrals - all wallets that signed up with this wallet's referral code
    referred_wallets = Referral.where(referred_by_wallet_id: wallet.id)
    total_referrals = referred_wallets.count

    # 2. Active referrals - wallets that have deposited (locked to the referral)
    active_referrals = referred_wallets.locked.count

    # 3. Total earned - sum of all referral rewards in wBTC (8 decimals)
    total_rewards_wei = wallet.referral_rewards.sum(&:amount_int)
    total_earned = total_rewards_wei.to_f / 1e8
    wbtc_rate = exchange_rates&.dig("wBTC")
    total_earned_usd = wbtc_rate ? total_earned * wbtc_rate : nil

    pending_rewards_wei = pending_rewards_wei_for(wallet)
    pending_rewards = wbtc_from_wei(pending_rewards_wei)
    pending_rewards_usd = wbtc_rate ? pending_rewards * wbtc_rate : nil

    {
      total_referrals:,
      active_referrals:,
      total_earned:,
      total_earned_usd:,
      pending_rewards:,
      pending_rewards_usd:,
      reward_rate_percentage:
    }
  end

  def referrals_for(wallet)
    # Get referrals where this wallet is the referrer, limited to 50
    referrals = Referral
      .where(referred_by_wallet_id: wallet.id)
      .includes(:wallet)
      .order(created_at: :desc)
      .limit(50)

    # Preload rewards for all referred wallets in one query
    referred_wallet_ids = referrals.map(&:wallet_id)
    rewards_by_wallet = ReferralReward
      .where(referrer_wallet_id: wallet.id, referred_wallet_id: referred_wallet_ids)
      .group(:referred_wallet_id)
      .sum("CAST(amount AS BIGINT)")

    # Preload total rewards (yield) for all referred wallets from harvest snapshots
    referred_addresses = referrals.map { |r| r.wallet.address.downcase }

    v1_yield_by_address = HarvestWalletSnapshot
      .joins(:harvest)
      .where(harvests: { contract_version: 1 })
      .where("LOWER(wallet_address) IN (?)", referred_addresses)
      .group("LOWER(wallet_address)")
      .sum("CAST(COALESCE(harvest_wallet_snapshots.user_rewards, '0') AS BIGINT)")

    v2_claimed_by_address = Claim
      .where("LOWER(wallet_address) IN (?)", referred_addresses)
      .group("LOWER(wallet_address)")
      .sum("CAST(amount AS numeric)")

    referrals.map do |referral|
      referred_wallet = referral.wallet
      first_deposit_at = referred_wallet.locked_to_referral_at
      expires_at = first_deposit_at ? first_deposit_at + 1.year : nil

      # Status: pending (no deposit), active (deposited, not expired), expired (past 1 year)
      status = if !referral.locked?
                 "pending"
      elsif expires_at && expires_at < Time.current
                 "expired"
      else
                 "active"
      end

      # Sum of referral rewards for this referred wallet (in wei, 8 decimals)
      rewards_wei = rewards_by_wallet[referred_wallet.id] || 0
      your_reward = rewards_wei.to_f / 1e8

      # Total yield from V1 snapshots + V2 claims
      v1_yield_wei = v1_yield_by_address[referred_wallet.address.downcase] || 0
      v2_claimed_wei = v2_claimed_by_address[referred_wallet.address.downcase] || 0
      total_yield = (v1_yield_wei + v2_claimed_wei).to_f / 1e8

      {
        address: shorten_address(referred_wallet.address),
        created_at: referral.created_at.iso8601,
        first_deposit_at: first_deposit_at&.iso8601,
        expires_at: expires_at&.iso8601,
        total_yield:,
        your_reward:,
        status:
      }
    end
  end

  def allocation_transactions_for(wallet)
    amounts_by_allocation = ReferralReward
      .for_referrer(wallet)
      .where.not(reward_allocation_id: nil)
      .group(:reward_allocation_id)
      .sum("CAST(amount AS BIGINT)")

    return [] if amounts_by_allocation.empty?

    allocations = RewardAllocation.where(id: amounts_by_allocation.keys)
      .order(created_at: :desc)

    allocations.map do |allocation|
      amount_int = amounts_by_allocation[allocation.id].to_i
      amount = wbtc_from_wei(amount_int)
      wbtc_rate = exchange_rates&.dig("wBTC")
      amount_usd = wbtc_rate ? amount * wbtc_rate : nil
      date = allocation.confirmed_at || allocation.submitted_at || allocation.created_at

      {
        id: "allocation-#{allocation.id}",
        type: "reward",
        amount:,
        amount_usd:,
        date: date&.iso8601,
        tx_hash: allocation.transaction_hash,
        status: allocation_status(allocation.status)
      }
    end
  end

  def pending_rewards_wei_for(wallet)
    ReferralReward.for_referrer(wallet).unallocated.sum("CAST(amount AS BIGINT)")
  end

  def allocation_status(status)
    case status
    when "confirmed"
      "completed"
    when "failed"
      "failed"
    else
      "pending"
    end
  end

  def wbtc_from_wei(amount)
    amount.to_f / 1e8
  end

  def shorten_address(address)
    return address if address.length <= 10

    "#{address[0..5]}...#{address[-4..]}"
  end

  def next_distribution_date
    today = Date.current
    days_until_distribution = (DISTRIBUTION_DAY - today.wday) % 7
    days_until_distribution = 7 if days_until_distribution.zero?
    today + days_until_distribution
  end
end
