# frozen_string_literal: true

namespace :referral_rewards do
  desc "Backfill V2 referral rewards from historical claims"
  task backfill_v2_from_claims: :environment do
    pending_before = Claim
      .joins(:contract)
      .left_outer_joins(:referral_reward)
      .where(contracts: { contract_version: 2 })
      .where(referral_rewards: { id: nil })
      .count

    puts "[referral_rewards:backfill_v2_from_claims] Pending claims before: #{pending_before}"

    totals = CalculateV2ReferralRewardsService.backfill_all_claims

    pending_after = Claim
      .joins(:contract)
      .left_outer_joins(:referral_reward)
      .where(contracts: { contract_version: 2 })
      .where(referral_rewards: { id: nil })
      .count

    puts "[referral_rewards:backfill_v2_from_claims] Contracts processed: #{totals[:contracts_processed]}"
    puts "[referral_rewards:backfill_v2_from_claims] Claims processed: #{totals[:claims_processed]}"
    puts "[referral_rewards:backfill_v2_from_claims] Rewards created: #{totals[:rewards_created]}"
    puts "[referral_rewards:backfill_v2_from_claims] Pending claims after: #{pending_after}"
  end
end
