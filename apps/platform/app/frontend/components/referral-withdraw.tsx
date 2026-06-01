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
import {
	Button,
	Card,
	CardContent,
	CardDescription,
	CardHeader,
	CardTitle,
	Skeleton,
} from "ui";
import { type Address, isAddress } from "viem";
import { useAccount, useReadContract, useWriteContract } from "wagmi";
import { useWallet } from "@/components/wallet-context";
import { fireClaimConfetti } from "@/lib/confetti";
import { useExchangeRates } from "@/lib/exchange-rates";
import type { ReferralWithdrawTranslations } from "@/lib/types";
import { useAddresses, useNetworkCheck, useTransactionFlow } from "@/onchain";
import { rewardsDistributorAbi } from "@/wagmi.generated";

interface ReferralWithdrawProps {
	pending?: number;
	translations: ReferralWithdrawTranslations;
	rewardTokenAddress: Address;
	nextDistributionDate?: string | null;
	onClaimed?: () => void;
	isWalletConnected?: boolean;
}

function ReferralWithdrawSkeleton({
	translations,
}: {
	translations: ReferralWithdrawTranslations;
}) {
	return (
		<Card>
			<CardHeader className="pb-4">
				<CardTitle className="flex items-center gap-2 text-base font-semibold sm:text-lg">
					<ArrowLineDown className="size-4 sm:size-5" />
					{translations.title}
				</CardTitle>
				<CardDescription className="text-sm">
					{translations.description}
				</CardDescription>
			</CardHeader>
			<CardContent className="space-y-4 sm:space-y-6">
				<div className="grid gap-3 sm:grid-cols-2 sm:gap-4">
					<div className="rounded-lg bg-muted/30 p-3 sm:p-4">
						<p className="text-xs text-muted-foreground sm:text-sm">
							{translations.available}
						</p>
						<div className="mt-1 flex items-baseline gap-1.5 sm:gap-2">
							<CurrencyBtc className="size-4 text-primary sm:size-5" />
							<Skeleton className="h-7 w-28 sm:h-8" />
						</div>
						<Skeleton className="mt-1 h-4 w-16" />
					</div>

					<div className="rounded-lg bg-muted/30 p-3 sm:p-4">
						<p className="text-xs text-muted-foreground sm:text-sm">
							{translations.pending}
						</p>
						<div className="mt-1 flex items-baseline gap-1.5 sm:gap-2">
							<CurrencyBtc className="size-4 text-muted-foreground sm:size-5" />
							<Skeleton className="h-7 w-28 sm:h-8" />
						</div>
						<Skeleton className="mt-1 h-4 w-20" />
					</div>
				</div>

				<Skeleton className="h-11 w-full" />

				<div className="flex items-start gap-2 rounded-lg bg-muted/30 p-2.5 sm:p-3">
					<Info className="mt-0.5 size-4 shrink-0 text-muted-foreground" />
					<Skeleton className="h-4 w-full" />
				</div>
			</CardContent>
		</Card>
	);
}

export function ReferralWithdraw({
	pending,
	translations,
	rewardTokenAddress,
	nextDistributionDate,
	onClaimed,
	isWalletConnected = true,
}: ReferralWithdrawProps) {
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
		query: {
			enabled: canReadClaimable,
		},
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
		return <ReferralWithdrawSkeleton translations={translations} />;
	}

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
		<Card>
			<CardHeader className="pb-4">
				<CardTitle className="flex items-center gap-2 text-base font-semibold sm:text-lg">
					<ArrowLineDown className="size-4 sm:size-5" />
					{translations.title}
				</CardTitle>
				<CardDescription className="text-sm">
					{translations.description}
				</CardDescription>
			</CardHeader>
			<CardContent className="space-y-4 sm:space-y-6">
				<div className="grid gap-3 sm:grid-cols-2 sm:gap-4">
					<div className="rounded-lg bg-muted/30 p-3 sm:p-4">
						<p className="text-xs text-muted-foreground sm:text-sm">
							{translations.available}
						</p>
						<div className="mt-1 flex items-baseline gap-1.5 sm:gap-2">
							<CurrencyBtc className="size-4 text-primary sm:size-5" />
							<span className="text-xl font-semibold tabular-nums text-primary sm:text-2xl">
								{claimable.toFixed(8)}
							</span>
							<span className="text-xs text-muted-foreground sm:text-sm">
								wBTC
							</span>
						</div>
						<p className="mt-1 text-xs text-muted-foreground">
							≈ ${claimableUsd.toFixed(2)}
						</p>
					</div>

					<div className="rounded-lg bg-muted/30 p-3 sm:p-4">
						<p className="text-xs text-muted-foreground sm:text-sm">
							{translations.pending}
						</p>
						<div className="mt-1 flex items-baseline gap-1.5 sm:gap-2">
							<CurrencyBtc className="size-4 text-muted-foreground sm:size-5" />
							<span className="text-xl font-semibold tabular-nums sm:text-2xl">
								{(pending ?? 0).toFixed(8)}
							</span>
							<span className="text-xs text-muted-foreground sm:text-sm">
								wBTC
							</span>
						</div>
						<p className="mt-1 text-xs text-muted-foreground">
							{translations.distributed.replace(
								"%{date}",
								nextDistributionShort,
							)}
						</p>
					</div>
				</div>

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
							{translations.confirm_in_wallet}
						</>
					) : withdrawFlow.isConfirming ? (
						<>
							<SpinnerGap className="mr-2 size-4 animate-spin" />
							{translations.processing}
						</>
					) : withdrawFlow.isSuccess ? (
						<>
							<Check className="mr-2 size-4" />
							{translations.claimed}
						</>
					) : withdrawFlow.isError ? (
						<>
							<WarningCircle className="mr-2 size-4" />
							{translations.try_again}
						</>
					) : (
						translations.button
					)}
				</Button>

				<div className="flex items-start gap-2 rounded-lg bg-muted/30 p-2.5 sm:p-3">
					<Info className="mt-0.5 size-4 shrink-0 text-muted-foreground" />
					<p className="text-xs text-muted-foreground">
						{translations.info.replace("%{date}", nextDistributionLong)}
					</p>
				</div>
			</CardContent>
		</Card>
	);
}
