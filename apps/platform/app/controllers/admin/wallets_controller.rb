# frozen_string_literal: true

class Admin::WalletsController < Admin::BaseController
  def index
    wallets = Wallet.order(created_at: :desc)

    # Apply search filter if provided
    if params[:search].present?
      search_term = ActiveRecord::Base.sanitize_sql_like(params[:search].strip).downcase
      wallets = wallets.where(
        "LOWER(address) LIKE ? OR LOWER(referral_code) LIKE ?",
        "%#{search_term}%",
        "%#{search_term}%"
      )
    end

    wallets = wallets.paginate(page: params[:page], per_page: PER_PAGE)

    render inertia: "admin/wallets", props: {
      wallets: wallets.as_json(only: [ :id, :address, :referral_code, :first_connected_at, :created_at ]),
      pagination: pagination_props(wallets),
      search: params[:search] || ""
    }
  end

  def show
    wallet = Wallet.find(params[:id])

    # Notes for this wallet
    wallet_notes = wallet.notes.includes(:author_user).order(created_at: :desc)

    # Wallets referred by this wallet (where this wallet's referral code was used)
    referred_wallets = Wallet.joins(:referrals)
                             .where(referrals: { referred_by_wallet_id: wallet.id })
                             .includes(:referrals)
                             .distinct
                             .order(created_at: :desc)

    # Calculate total rewards earned from each referred wallet
    rewards_by_referred_wallet = ReferralReward
      .for_referrer(wallet)
      .group_by(&:referred_wallet_id)
      .transform_values do |rewards|
        rewards.sum { |r| r.amount.to_i }.to_s
      end

    # This wallet's own referrals (when this wallet used someone's referral code)
    own_referrals = wallet.referrals.includes(:referred_by_wallet).order(created_at: :desc)

    # Deposit, withdraw, and reward-claim events for this wallet (V1 + V2)
    wallet_events = ContractEvent
      .where(
        event_name: [
          ContractEvent::DEPOSIT,
          ContractEvent::WITHDRAW,
          ContractEvent::YIELD_CLAIMED,
          ContractEvent::V2_DEPOSIT,
          ContractEvent::V2_WITHDRAW,
          ContractEvent::REWARDS_CLAIMED
        ]
      )
      .where(
        "LOWER(owner_address) = :address",
        address: wallet.address.downcase
      )
      .order(block_number: :desc, log_index: :desc)
      .paginate(page: params[:events_page], per_page: 10)

    # Referral rewards earned by this wallet (as a referrer)
    referral_rewards = ReferralReward
      .for_referrer(wallet)
      .includes(:referred_wallet, :harvest)
      .order(created_at: :desc)

    # Contract addresses are env-backed, not DB columns.
    contract_names = Contract.active.filter_map do |contract|
      address = Contract.safe_address(contract)
      next unless address

      [ address, contract.name ]
    end.to_h

    # Lifetime earnings: V1 harvest snapshots + V2 realized claims
    v1_wei = HarvestWalletSnapshot
      .for_wallet(wallet.address)
      .joins(:harvest)
      .where(harvests: { contract_version: 1 })
      .sum("COALESCE(harvest_wallet_snapshots.user_rewards::numeric, 0)")
    v2_wei = Claim
      .for_wallet(wallet.address)
      .sum("CAST(amount AS numeric)")
    total_wbtc_earned = (v1_wei + v2_wei).to_f / 1e8
    wbtc_rate = exchange_rates&.dig("wBTC")
    usd_value = wbtc_rate ? total_wbtc_earned * wbtc_rate : 0

    render inertia: "admin/wallet", props: {
      wallet: wallet.as_json(
        only: [ :id, :address, :referral_code, :first_connected_at, :last_connect_at, :last_ip, :message, :created_at, :updated_at, :locked_to_referral_at ].then { |fields| current_user&.admin_role? ? fields : fields - [ :last_ip ] },
        include: {
          locked_to_referral: {
            only: [ :id, :referral_code, :created_at ],
            include: {
              referred_by_wallet: { only: [ :id, :address, :referral_code ] }
            }
          }
        }
      ),
      wallet_notes: wallet_notes.map do |note|
        note.as_json(only: [ :id, :content, :created_at ]).merge(
          author_user: note.author_user&.as_json(only: [ :id, :email ])
        )
      end,
      referred_wallets: referred_wallets.map do |referred_wallet|
        referral = referred_wallet.referrals.find { |r| r.referred_by_wallet_id == wallet.id }
        {
          id: referred_wallet.id,
          address: referred_wallet.address,
          referral_code: referred_wallet.referral_code,
          created_at: referred_wallet.created_at,
          total_rewards: rewards_by_referred_wallet[referred_wallet.id] || "0",
          locked: referral&.locked || false
        }
      end,
      own_referrals: own_referrals.as_json(
        only: [ :id, :referral_code, :locked, :created_at ],
        include: {
          referred_by_wallet: { only: [ :id, :address, :referral_code ] }
        }
      ),
      wallet_events: wallet_events.as_json(
        only: [ :id, :event_name, :args, :contract_address, :transaction_hash, :block_number, :block_timestamp ]
      ),
      events_pagination: pagination_props(wallet_events),
      lifetime_earnings: {
        total_wbtc_earned:,
        usd_value:
      },
      contract_names:,
      referral_rewards: referral_rewards.as_json(
        only: [ :id, :amount, :created_at ],
        include: {
          referred_wallet: { only: [ :id, :address, :referral_code ] },
          harvest: {
            only: [ :id, :transaction_hash, :block_number, :created_at ]
          }
        }
      )
    }
  end
end
