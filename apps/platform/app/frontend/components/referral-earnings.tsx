"use client";

import {
	ArrowLineDown,
	Check,
	CurrencyBtc,
	Info,
	SpinnerGap,
	WarningCircle,
} from "@phosphor-icons/react";
import { useCallback, useEffect, useRef } from "react";
import { Button, Eyebrow, Heading, Skeleton, Text } from "ui";
import { type Address, isAddress } from "viem";
import { useAccount, useReadContract, useWriteContract } from "wagmi";
import { useWallet } from "@/components/wallet-context";
import { fireClaimConfetti } from "@/lib/confetti";
import { useExchangeRates } from "@/lib/exchange-rates";
import type { ReferralWithdrawTranslations } from "@/lib/types";
import { useAddresses, useNetworkCheck, useTransactionFlow } from "@/onchain";
import { rewardsDistributorAbi } from "@/wagmi.generated";
import type { ReferralStatsData } from "./referral-stats";

interface ReferralEarningsProps {
	stats: ReferralStatsData | null;
	withdrawTranslations: ReferralWithdrawTranslations;
	rewardTokenAddress: Address;
	nextDistributionDate?: string | null;
	onClaimed?: () => void;
	isWalletConnected?: boolean;
}

function EarningsSkeleton({
	withdrawTranslations,
}: {
	withdrawTranslations: ReferralWithdrawTranslations;
}) {
	return (
		<div className="flex h-full flex-col rounded-2xl bg-card p-6 sm:p-8">
			<div className="flex items-center gap-2">
				<ArrowLineDown className="size-5" />
				<Heading as="h2" size="sm" weight="medium">
					{withdrawTranslations.title}
				</Heading>
			</div>
			<div className="mt-6 space-y-4">
				<div className="rounded-xl bg-muted/30 p-4">
					<Skeleton className="h-3 w-20" />
					<Skeleton className="mt-3 h-8 w-36" />
					<Skeleton className="mt-1 h-4 w-16" />
				</div>
				<div className="rounded-xl bg-muted/30 p-4">
					<Skeleton className="h-3 w-20" />
					<Skeleton className="mt-3 h-8 w-36" />
					<Skeleton className="mt-1 h-4 w-24" />
				</div>
			</div>
			<Skeleton className="mt-6 h-11 w-full" />
		</div>
	);
}

export function ReferralEarnings({
	stats,
	withdrawTranslations,
	rewardTokenAddress,
	nextDistributionDate,
	onClaimed,
	isWalletConnected = true,
}: ReferralEarningsProps) {
	const { wallet } = useWallet();
	const { isConnected, address } = useAccount();
	const { toUsd } = useExchangeRates();
	const { rewardsDistributor } = useAddresses();
	const { isWrongNetwork } = useNetworkCheck();
	const withdrawFlow = useTransactionFlow();
	const { writeContractAsync } = useWriteContract();
	const lastCelebratedHash = useRef<string | null>(null);
	const zeroAddress = "0x0000000000000000000000000000000000000000";
	const safeRewardTokenAddress = isAddress(rewardTokenAddress)
		? rewardTokenAddress
		: zeroAddress;
	const walletAddress = (wallet?.address ?? address) as Address | undefined;
	const canReadClaimable =
		Boolean(walletAddress && rewardsDistributor) &&
		isAddress(rewardTokenAddress);

	const { data: claimableData, refetch: refetchClaimable } = useReadContract({
		address: rewardsDistributor,
		abi: rewardsDistributorAbi,
		functionName: "claimable",
		args: [safeRewardTokenAddress, walletAddress ?? zeroAddress],
		query: { enabled: canReadClaimable },
	});

	const claimable = claimableData ? Number(claimableData) / 1e8 : 0;
	const claimableUsd = toUsd(claimable, "wBTC");

	const handleWithdraw = useCallback(async () => {
		if (!address || claimable <= 0 || !isAddress(rewardTokenAddress)) return;
		await withdrawFlow.execute({}, async () => {
			const hash = await writeContractAsync({
				address: rewardsDistributor,
				abi: rewardsDistributorAbi,
				functionName: "claim",
				args: [safeRewardTokenAddress],
			});
			return hash;
		});
	}, [
		address,
		claimable,
		rewardTokenAddress,
		rewardsDistributor,
		safeRewardTokenAddress,
		writeContractAsync,
		withdrawFlow,
	]);

	useEffect(() => {
		if (!withdrawFlow.isSuccess || !withdrawFlow.hash) return;
		if (lastCelebratedHash.current === withdrawFlow.hash) return;
		lastCelebratedHash.current = withdrawFlow.hash;
		fireClaimConfetti();
		void refetchClaimable();
		onClaimed?.();
	}, [withdrawFlow.isSuccess, withdrawFlow.hash, onClaimed, refetchClaimable]);

	if (!isWalletConnected) {
		return <EarningsSkeleton withdrawTranslations={withdrawTranslations} />;
	}

	const pendingRewards = stats?.pending_rewards ?? 0;

	const nextDistributionShort = nextDistributionDate
		? new Date(nextDistributionDate).toLocaleDateString("en-US", {
				month: "short",
				day: "numeric",
			})
		: "—";

	const nextDistributionLong = nextDistributionDate
		? new Date(nextDistributionDate).toLocaleDateString("en-US", {
				weekday: "long",
				month: "short",
				day: "numeric",
			})
		: "—";

	return (
		<div className="flex h-full flex-col rounded-2xl bg-card p-6 sm:p-8">
			{/* Header */}
			<div className="flex items-center gap-2">
				<ArrowLineDown className="size-5" />
				<Heading as="h2" size="sm" weight="medium">
					{withdrawTranslations.title}
				</Heading>
			</div>

			{/* Claimable + Pending blocks */}
			<div className="mt-6 flex flex-1 flex-col gap-3">
				<div className="rounded-xl bg-muted/30 p-4">
					<Eyebrow as="p" size="sm">
						{withdrawTranslations.available}
					</Eyebrow>
					<div className="mt-2 flex items-baseline gap-1.5">
						<CurrencyBtc className="size-5 text-primary" weight="duotone" />
						<span className="font-display text-xl font-semibold tracking-[-0.02em] text-primary sm:text-2xl">
							{claimable.toFixed(8)}
						</span>
						<Text as="span" size="sm">
							wBTC
						</Text>
					</div>
					<Text as="p" size="sm" className="mt-0.5">
						≈ ${claimableUsd.toFixed(2)}
					</Text>
				</div>

				<div className="rounded-xl bg-muted/30 p-4">
					<Eyebrow as="p" size="sm">
						{withdrawTranslations.pending}
					</Eyebrow>
					<div className="mt-2 flex items-baseline gap-1.5">
						<CurrencyBtc className="size-5 text-primary" weight="duotone" />
						<span className="font-display text-xl font-semibold tracking-[-0.02em] sm:text-2xl">
							{pendingRewards.toFixed(8)}
						</span>
						<Text as="span" size="sm">
							wBTC
						</Text>
					</div>
					<Text as="p" size="sm" className="mt-0.5">
						{withdrawTranslations.distributed.replace(
							"%{date}",
							nextDistributionShort,
						)}
					</Text>
				</div>
			</div>

			{/* Claim button */}
			<div className="mt-6">
				<Button
					variant="solid"
					colorScheme="primary"
					className="w-full"
					size="default"
					onClick={withdrawFlow.isError ? withdrawFlow.reset : handleWithdraw}
					disabled={
						withdrawFlow.isPending ||
						!isConnected ||
						isWrongNetwork ||
						claimable <= 0
					}
				>
					{withdrawFlow.isWaitingSignature ? (
						<>
							<SpinnerGap className="mr-2 size-4 animate-spin" />
							{withdrawTranslations.confirm_in_wallet}
						</>
					) : withdrawFlow.isConfirming ? (
						<>
							<SpinnerGap className="mr-2 size-4 animate-spin" />
							{withdrawTranslations.processing}
						</>
					) : withdrawFlow.isSuccess ? (
						<>
							<Check className="mr-2 size-4" />
							{withdrawTranslations.claimed}
						</>
					) : withdrawFlow.isError ? (
						<>
							<WarningCircle className="mr-2 size-4" />
							{withdrawTranslations.try_again}
						</>
					) : (
						withdrawTranslations.button
					)}
				</Button>

				<div className="mt-3 flex items-start gap-2">
					<Info className="mt-0.5 size-3.5 shrink-0 text-muted-foreground" />
					<Text as="p" size="sm" className="text-xs">
						{withdrawTranslations.info.replace("%{date}", nextDistributionLong)}
					</Text>
				</div>
			</div>
		</div>
	);
}
