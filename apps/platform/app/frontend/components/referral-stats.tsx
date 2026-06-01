import { Clock, TrendUp, Users } from "@phosphor-icons/react";
import { StatCard, StatCardGroup } from "ui";
import type { ReferralStatsTranslations } from "@/lib/types";

export interface ReferralStatsData {
	total_referrals: number;
	active_referrals: number;
	total_earned: number;
	total_earned_usd: number | null;
	pending_rewards: number;
	pending_rewards_usd: number | null;
	reward_rate_percentage: number;
}

interface ReferralStatsProps {
	stats: ReferralStatsData | null;
	translations: ReferralStatsTranslations;
	isWalletConnected?: boolean;
}

function ReferralStatsSkeleton({
	translations,
}: {
	translations: ReferralStatsTranslations;
}) {
	return (
		<StatCardGroup columns={4}>
			<StatCard
				label={translations.total_referrals}
				icon={Users}
				value=""
				loading
			/>
			<StatCard
				label={translations.total_earned}
				token="btc"
				value=""
				loading
			/>
			<StatCard
				label={translations.pending_rewards}
				icon={Clock}
				value=""
				loading
			/>
			<StatCard
				label={translations.reward_rate}
				icon={TrendUp}
				value=""
				loading
			/>
		</StatCardGroup>
	);
}

export function ReferralStats({
	stats,
	translations,
	isWalletConnected = true,
}: ReferralStatsProps) {
	if (!isWalletConnected) {
		return <ReferralStatsSkeleton translations={translations} />;
	}
	const totalReferrals = stats?.total_referrals ?? 0;
	const activeReferrals = stats?.active_referrals ?? 0;
	const totalEarned = stats?.total_earned ?? 0;
	const totalEarnedUsd = stats?.total_earned_usd;
	const pendingRewards = stats?.pending_rewards ?? 0;
	const pendingRewardsUsd = stats?.pending_rewards_usd;
	const rewardRatePercentage = stats?.reward_rate_percentage ?? 10;

	return (
		<StatCardGroup columns={4}>
			<StatCard
				label={translations.total_referrals}
				icon={Users}
				value={totalReferrals}
				secondary={translations.active.replace(
					"%{count}",
					String(activeReferrals),
				)}
			/>
			<StatCard
				label={translations.total_earned}
				token="btc"
				tone="primary"
				value={totalEarned.toFixed(8)}
				unit="wBTC"
				secondary={
					totalEarnedUsd != null ? `≈ $${totalEarnedUsd.toFixed(2)}` : undefined
				}
			/>
			<StatCard
				label={translations.pending_rewards}
				icon={Clock}
				value={pendingRewards.toFixed(8)}
				unit="wBTC"
				secondary={translations.next_week.replace(
					"%{amount}",
					(pendingRewardsUsd ?? 0).toFixed(2),
				)}
			/>
			<StatCard
				label={translations.reward_rate}
				icon={TrendUp}
				tone="success"
				value={rewardRatePercentage}
				unit="%"
				secondary={translations.reward_rate_description}
			/>
		</StatCardGroup>
	);
}
