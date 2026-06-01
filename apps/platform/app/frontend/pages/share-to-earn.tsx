import { router } from "@inertiajs/react";
import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { PageHeader, Text } from "ui";
import { type Address, isAddress, parseAbiItem } from "viem";
import { useAccount, usePublicClient } from "wagmi";
import { HowItWorks } from "@/components/how-it-works";
import { ReferralEarnings } from "@/components/referral-earnings";
import {
	type ReferralData,
	ReferralHistory,
} from "@/components/referral-history";
import { ReferralLink } from "@/components/referral-link";
import {
	ReferralStats,
	type ReferralStatsData,
} from "@/components/referral-stats";
import {
	type ReferralTransaction,
	ReferralTransactions,
} from "@/components/referral-transactions";
import { useWallet } from "@/components/wallet-context";
import { useExchangeRates } from "@/lib/exchange-rates";
import type { ShareToEarnTranslations } from "@/lib/types";
import { useAddresses } from "@/onchain/addresses";
import Layout from "../layouts/app-layout";

// Cache block timestamps in localStorage since they're immutable
const BLOCK_TIMESTAMP_CACHE_KEY = "ern:blockTimestamps";

function getBlockTimestampCache(): Map<string, bigint> {
	try {
		const cached = localStorage.getItem(BLOCK_TIMESTAMP_CACHE_KEY);
		if (cached) {
			const parsed = JSON.parse(cached) as Record<string, string>;
			return new Map(Object.entries(parsed).map(([k, v]) => [k, BigInt(v)]));
		}
	} catch {
		// Ignore parse errors
	}
	return new Map();
}

function saveBlockTimestampCache(cache: Map<string, bigint>) {
	try {
		const obj: Record<string, string> = {};
		cache.forEach((v, k) => {
			obj[k] = v.toString();
		});
		localStorage.setItem(BLOCK_TIMESTAMP_CACHE_KEY, JSON.stringify(obj));
	} catch {
		// Ignore storage errors (quota exceeded, etc.)
	}
}

interface ShareToEarnPageProps {
	referral_stats: ReferralStatsData | null;
	referrals: ReferralData[];
	allocation_transactions: ReferralTransaction[];
	next_distribution_date?: string | null;
	referral_cookie_max_age_in_days: number;
	translations: ShareToEarnTranslations;
	txHistoryPageSize?: number;
}

export default function ShareToEarnPage({
	referral_stats,
	referrals,
	allocation_transactions,
	translations,
	next_distribution_date,
	referral_cookie_max_age_in_days,
	txHistoryPageSize,
}: ShareToEarnPageProps) {
	const { wallet } = useWallet();
	const { address } = useAccount();
	const { toUsd } = useExchangeRates();
	const {
		rewardsDistributor,
		tokenAddresses: { wbtc: rewardTokenAddress },
	} = useAddresses();
	const zeroAddress = "0x0000000000000000000000000000000000000000";
	const safeRewardTokenAddress = isAddress(rewardTokenAddress ?? "")
		? (rewardTokenAddress as Address)
		: (zeroAddress as Address);
	const publicClient = usePublicClient();
	const [localReferralStats, setLocalReferralStats] = useState(referral_stats);
	const rewardRate = localReferralStats?.reward_rate_percentage ?? 10;
	const [referralTransactions, setReferralTransactions] = useState<
		ReferralTransaction[]
	>([]);
	const [claimsLoading, setClaimsLoading] = useState<boolean>(false);

	useEffect(() => {
		setLocalReferralStats(referral_stats);
	}, [referral_stats]);

	useEffect(() => {
		if (!wallet) {
			setLocalReferralStats(null);
		}
	}, [wallet]);

	useEffect(() => {
		const currentAddress = wallet?.address ?? null;
		const isNowConnected = currentAddress !== null;
		const needsReferralData = localReferralStats == null;

		if (isNowConnected && needsReferralData) {
			router.reload({
				only: ["referral_stats", "referrals", "allocation_transactions"],
			});
		}
	}, [wallet, localReferralStats]);

	const timestampCacheRef = useRef<Map<string, bigint> | null>(null);

	const fetchClaimedTransactions = useCallback(async () => {
		if (!address || !publicClient || !isAddress(rewardTokenAddress ?? "")) {
			setReferralTransactions([]);
			return;
		}

		setClaimsLoading(true);

		const startBlock = import.meta.env.VITE_REWARDS_DISTRIBUTOR_START_BLOCK
			? BigInt(import.meta.env.VITE_REWARDS_DISTRIBUTOR_START_BLOCK)
			: 0n;

		try {
			const claimedEvent = parseAbiItem(
				"event Claimed(address indexed token, address indexed user, uint256 amount)",
			);
			const logs = await publicClient.getLogs({
				address: rewardsDistributor,
				event: claimedEvent,
				args: { token: safeRewardTokenAddress, user: address },
				fromBlock: startBlock,
				toBlock: "latest",
			});

			if (!timestampCacheRef.current) {
				timestampCacheRef.current = getBlockTimestampCache();
			}
			const cache = timestampCacheRef.current;

			const allBlockNumbers = Array.from(
				new Set(logs.map((log) => log.blockNumber).filter(Boolean)),
			);
			const uncachedBlocks = allBlockNumbers.filter(
				(bn) => !cache.has(bn.toString()),
			);

			if (uncachedBlocks.length > 0) {
				const BATCH_SIZE = 3;
				const BATCH_DELAY_MS = 150;

				for (let i = 0; i < uncachedBlocks.length; i += BATCH_SIZE) {
					const batch = uncachedBlocks.slice(i, i + BATCH_SIZE);
					const results = await Promise.all(
						batch.map(async (blockNumber) => {
							const block = await publicClient.getBlock({ blockNumber });
							return [blockNumber, block.timestamp] as const;
						}),
					);
					results.forEach(([num, timestamp]) => {
						cache.set(num.toString(), timestamp);
					});

					if (i + BATCH_SIZE < uncachedBlocks.length) {
						await new Promise((resolve) => setTimeout(resolve, BATCH_DELAY_MS));
					}
				}

				saveBlockTimestampCache(cache);
			}

			const mapped = logs.map((log) => {
				const amount = Number(log.args.amount) / 1e8;
				const amountUsd = toUsd(amount, "wBTC");
				const timestamp = log.blockNumber
					? cache.get(log.blockNumber.toString())
					: undefined;
				const date = timestamp
					? new Date(Number(timestamp) * 1000).toISOString()
					: null;

				return {
					id: `claim-${log.transactionHash}-${log.logIndex}`,
					type: "withdraw" as const,
					amount,
					amount_usd: amountUsd,
					date,
					tx_hash: log.transactionHash,
					status: "completed" as const,
				};
			});

			setReferralTransactions(
				mapped.sort((a, b) => {
					const left = a.date ? new Date(a.date).getTime() : 0;
					const right = b.date ? new Date(b.date).getTime() : 0;
					return right - left;
				}),
			);
		} finally {
			setClaimsLoading(false);
		}
	}, [
		address,
		publicClient,
		rewardsDistributor,
		rewardTokenAddress,
		safeRewardTokenAddress,
		toUsd,
	]);

	useEffect(() => {
		void fetchClaimedTransactions();
	}, [fetchClaimedTransactions]);

	const combinedTransactions = useMemo(() => {
		return [...allocation_transactions, ...referralTransactions].sort(
			(a, b) => {
				const left = a.date ? new Date(a.date).getTime() : 0;
				const right = b.date ? new Date(b.date).getTime() : 0;
				return right - left;
			},
		);
	}, [allocation_transactions, referralTransactions]);

	const isAuthenticated = !!wallet;
	const transactionsLoading = isAuthenticated && claimsLoading;

	const statsWithOnchainPending = localReferralStats
		? {
				...localReferralStats,
				pending_rewards: localReferralStats.pending_rewards,
				pending_rewards_usd: localReferralStats.pending_rewards_usd,
			}
		: localReferralStats;

	return (
		<Layout translations={translations}>
			<PageHeader
				title={translations.page.title}
				description={translations.page.description.replace(
					"%{rate}",
					String(rewardRate),
				)}
			/>

			<ReferralStats
				stats={statsWithOnchainPending}
				translations={translations.components.referral_stats}
				isWalletConnected={isAuthenticated}
			/>

			<ReferralLink translations={translations.components.referral_link} />

			{/* ── How It Works + Earnings sidebar ── */}
			<div className="grid grid-cols-1 gap-6 lg:grid-cols-[1fr_400px] lg:items-stretch sm:gap-8">
				<HowItWorks translations={translations.components.how_it_works} />
				<ReferralEarnings
					stats={localReferralStats}
					withdrawTranslations={translations.components.referral_withdraw}
					rewardTokenAddress={safeRewardTokenAddress}
					nextDistributionDate={next_distribution_date}
					onClaimed={() => {
						void fetchClaimedTransactions();
					}}
					isWalletConnected={isAuthenticated}
				/>
			</div>

			{/* ── Data tables (hidden when empty) ── */}
			{isAuthenticated && referrals.length > 0 && (
				<ReferralHistory
					referrals={referrals}
					translations={translations.components.referral_history}
					referralCookieMaxAgeDays={referral_cookie_max_age_in_days}
					isWalletConnected={isAuthenticated}
				/>
			)}
			{isAuthenticated && combinedTransactions.length > 0 && (
				<ReferralTransactions
					transactions={combinedTransactions}
					loading={transactionsLoading}
					translations={translations.components.referral_transactions}
					pageSize={txHistoryPageSize}
					isWalletConnected={isAuthenticated}
				/>
			)}

			<footer className="pt-6 text-center">
				<Text size="sm">{translations.page.footer.calculation}</Text>
				<Text size="sm" className="mt-1">
					{translations.page.footer.bonus.replace(
						"%{rate}",
						String(rewardRate),
					)}
				</Text>
			</footer>
		</Layout>
	);
}
