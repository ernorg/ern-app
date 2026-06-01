# frozen_string_literal: true

class Admin::ReferralRewardsController < Admin::BaseController
  def index
    rewards = ReferralReward.includes(:referrer_wallet, :referred_wallet, :harvest, :contract, :claim, :reward_allocation)
                            .order(created_at: :desc)

    # Apply search filter if provided
    if params[:search].present?
      search_term = params[:search].strip.downcase
      ids = Wallet.search(search_term).limit(10).pluck(:id)
      rewards = rewards.where(referrer_wallet_id: ids).or(rewards.where(referred_wallet_id: ids))
    end

    rewards = rewards.paginate(page: params[:page], per_page: PER_PAGE)

    render inertia: "admin/referral-rewards", props: {
      rewards: rewards.map { |reward| referral_reward_json(reward) },
      pagination: pagination_props(rewards),
      search: params[:search] || ""
    }
  end

  private

  def referral_reward_json(reward)
    {
      id: reward.id,
      amount: reward.amount,
      referrer_wallet: {
        id: reward.referrer_wallet.id,
        address: reward.referrer_wallet.address,
        referral_code: reward.referrer_wallet.referral_code
      },
      referred_wallet: {
        id: reward.referred_wallet.id,
        address: reward.referred_wallet.address,
        referral_code: reward.referred_wallet.referral_code
      },
      harvest: reward.harvest && {
        id: reward.harvest.id,
        transaction_hash: reward.harvest.transaction_hash,
        block_number: reward.harvest.block_number,
        block_timestamp: reward.harvest.block_timestamp
      },
      contract: reward.contract && {
        id: reward.contract.id,
        name: reward.contract.name,
        contract_version: reward.contract.contract_version
      },
      claim: reward.claim && {
        id: reward.claim.id,
        transaction_hash: reward.claim.transaction_hash,
        block_number: reward.claim.block_number,
        block_timestamp: reward.claim.block_timestamp
      },
      reward_allocation: reward.reward_allocation && {
        id: reward.reward_allocation.id,
        status: reward.reward_allocation.status
      }
    }
  end
end
