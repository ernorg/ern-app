"use client";

import { Link, usePage } from "@inertiajs/react";
import {
	ArrowLineUp,
	Check,
	Info,
	SpinnerGap,
	WarningCircle,
} from "@phosphor-icons/react";
import { useQueryClient } from "@tanstack/react-query";
import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { toast } from "sonner";
import {
	Button,
	Card,
	CardContent,
	CardDescription,
	CardHeader,
	CardTitle,
	Eyebrow,
	Input,
	Label,
	Skeleton,
	Tooltip,
	TooltipContent,
	TooltipTrigger,
} from "ui";
import { type Address, isAddress, zeroAddress } from "viem";
import { useAccount, useReadContract, useReadContracts } from "wagmi";
import { fireClaimConfetti, fireWithdrawConfetti } from "@/lib/confetti";
import { useExchangeRates } from "@/lib/exchange-rates";
import { getExplorerTxUrl } from "@/lib/explorer-urls";
import { formatDisplayAmount, sanitizeDecimalInput } from "@/lib/format-amount";
import { formatTimeRemaining } from "@/lib/format-time";
import { localizedPath } from "@/lib/locale";
import { EVENTS, trackEvent } from "@/lib/posthog";
import type {
	DepositWithdrawTranslations,
	ErrorTranslations,
	SharedProps,
} from "@/lib/types";
import {
	type ErnVaultAddresses,
	formatTokenAmount,
	formatTokenAmountForInput,
	parseFormattedNumber,
	parseTokenAmount,
	TOKEN_DECIMALS,
	useNetworkCheck,
	useTransactionFlow,
} from "@/onchain";
import { useVaults } from "@/onchain/vault-context";
import {
	ernAbi,
	ernVaultV2Abi,
	useReadErnApplicableFee,
	useWriteErnVaultV2Withdraw,
	useWriteErnWithdraw,
} from "@/wagmi.generated";
import { ClaimConfirmDialog } from "./claim-confirm-dialog";
import type { TransactionCompletedDetails } from "./deposit-card";

type WithdrawAsset = "USDC" | "USDT" | "wBTC" | null;

interface WithdrawCardProps {
	translations: DepositWithdrawTranslations;
	errorTranslations: ErrorTranslations;
	vaultAddresses: ErnVaultAddresses;
	onTransactionComplete?: (details: TransactionCompletedDetails) => void;
	/** Renders form only (no card chrome); for use inside a dialog */
	variant?: "card" | "embedded";
	/** When set (e.g. vault detail), hide asset picker — only withdraw this vault underlying */
	fixedWithdrawAsset?: "USDC" | "USDT";
	/** Vault detail: same on-chain vault as position reads */
	pageVaultAddress?: Address;
	pageVaultVersion?: 1 | 2;
}

/**
 * Withdraw card component for withdrawing USDC/USDT or claiming wBTC yield
 */
export function WithdrawCard({
	translations,
	errorTranslations,
	vaultAddresses,
	onTransactionComplete,
	variant = "card",
	fixedWithdrawAsset,
	pageVaultAddress,
	pageVaultVersion,
}: WithdrawCardProps) {
	const { isConnected, address } = useAccount();
	const { props } = usePage<SharedProps>();
	const currentLocale = props.current_locale ?? "en";
	const { isWrongNetwork, chainId } = useNetworkCheck();
	const queryClient = useQueryClient();
	const { toUsd } = useExchangeRates();
	const writeV1Withdraw = useWriteErnWithdraw();
	const writeV2Withdraw = useWriteErnVaultV2Withdraw();
	const {
		usdcVault,
		usdtVault,
		depositedUsdc,
		depositedUsdt,
		depositedUsdcRaw,
		depositedUsdtRaw,
		earnedWbtc,
		earnedWbtcFormatted,
		earnedWbtcRaw,
		isLoading: isLoadingBalances,
		refetchAll,
	} = useVaults();

	const usePageVaultScope =
		!!pageVaultAddress &&
		isAddress(pageVaultAddress) &&
		!!fixedWithdrawAsset &&
		(fixedWithdrawAsset === "USDC" || fixedWithdrawAsset === "USDT") &&
		(pageVaultVersion === 1 || pageVaultVersion === 2);

	const pv = (pageVaultAddress ?? zeroAddress) as Address;

	const pageV1ReadsEnabled =
		usePageVaultScope && pageVaultVersion === 1 && !!address && isConnected;
	const { data: pageV1Position, isLoading: pageV1PositionLoading } =
		useReadContracts({
			contracts: [
				{
					address: pv,
					abi: ernAbi,
					functionName: "balanceOf",
					args: address ? [address] : undefined,
				},
				{
					address: pv,
					abi: ernAbi,
					functionName: "claimableYield",
					args: address ? [address] : undefined,
				},
				{
					address: pv,
					abi: ernAbi,
					functionName: "isLocked",
					args: address ? [address] : undefined,
				},
				{
					address: pv,
					abi: ernAbi,
					functionName: "isHardLocked",
					args: address ? [address] : undefined,
				},
				{
					address: pv,
					abi: ernAbi,
					functionName: "unlockTime",
					args: address ? [address] : undefined,
				},
			],
			query: { enabled: pageV1ReadsEnabled, staleTime: 30_000 },
		});

	const { data: pageV1VaultState, isLoading: pageV1VaultStateLoading } =
		useReadContracts({
			contracts: [
				{ address: pv, abi: ernAbi, functionName: "totalAssets" },
				{ address: pv, abi: ernAbi, functionName: "totalSupply" },
				{ address: pv, abi: ernAbi, functionName: "withdrawFee" },
				{ address: pv, abi: ernAbi, functionName: "lockPeriod" },
			],
			query: { enabled: pageV1ReadsEnabled, staleTime: 60_000 },
		});

	const pageV2ReadsEnabled =
		usePageVaultScope && pageVaultVersion === 2 && !!address && isConnected;
	const { data: pageV2Position, isLoading: pageV2PositionLoading } =
		useReadContracts({
			contracts: [
				{
					address: pv,
					abi: ernVaultV2Abi,
					functionName: "balanceOf",
					args: address ? [address] : undefined,
				},
				{
					address: pv,
					abi: ernVaultV2Abi,
					functionName: "earned",
					args: address ? [address] : undefined,
				},
			],
			query: { enabled: pageV2ReadsEnabled, staleTime: 30_000 },
		});

	const sharesV2 =
		pageV2Position?.[0]?.status === "success"
			? (pageV2Position[0].result as bigint)
			: 0n;
	const convertV2Enabled =
		pageV2ReadsEnabled && pageV2Position?.[0]?.status === "success";

	const { data: assetsV2, isFetching: pageV2ConvertFetching } = useReadContract(
		{
			address: pv,
			abi: ernVaultV2Abi,
			functionName: "convertToAssets",
			args: [sharesV2],
			query: { enabled: convertV2Enabled, staleTime: 30_000 },
		},
	);

	const pageBalanceUnderlying = useMemo(() => {
		if (!usePageVaultScope) return 0n;
		if (pageVaultVersion === 1) {
			return pageV1Position?.[0]?.status === "success"
				? (pageV1Position[0].result as bigint)
				: 0n;
		}
		if (assetsV2 === undefined) return 0n;
		return assetsV2 as bigint;
	}, [usePageVaultScope, pageVaultVersion, pageV1Position, assetsV2]);

	const pageClaimableWbtc = useMemo(() => {
		if (!usePageVaultScope) return 0n;
		if (pageVaultVersion === 1) {
			return pageV1Position?.[1]?.status === "success"
				? (pageV1Position[1].result as bigint)
				: 0n;
		}
		return pageV2Position?.[1]?.status === "success"
			? (pageV2Position[1].result as bigint)
			: 0n;
	}, [usePageVaultScope, pageVaultVersion, pageV1Position, pageV2Position]);

	const pageV1IsLocked =
		pageV1Position?.[2]?.status === "success"
			? (pageV1Position[2].result as boolean)
			: false;
	const pageV1UnlockTime =
		pageV1Position?.[4]?.status === "success"
			? (pageV1Position[4].result as bigint)
			: 0n;
	const pageV1WithdrawFeeBps =
		pageV1VaultState?.[2]?.status === "success"
			? (pageV1VaultState[2].result as bigint)
			: 0n;

	const pageBalancesLoading =
		usePageVaultScope &&
		(pageVaultVersion === 1
			? pageV1PositionLoading || pageV1VaultStateLoading
			: pageV2PositionLoading || (convertV2Enabled && pageV2ConvertFetching));

	// Wall clock timestamp for countdown (updates every second)
	const [now, setNow] = useState(() => Math.floor(Date.now() / 1000));

	// Update timestamp every second for smooth countdown
	useEffect(() => {
		const interval = setInterval(() => {
			setNow(Math.floor(Date.now() / 1000));
		}, 1000);
		return () => clearInterval(interval);
	}, []);

	// Local state (picker only when `fixedWithdrawAsset` is unset)
	const [selectedWithdrawAsset, setSelectedWithdrawAsset] =
		useState<WithdrawAsset>(null);
	const withdrawAsset = fixedWithdrawAsset ?? selectedWithdrawAsset;
	const [withdrawAmount, setWithdrawAmount] = useState("");
	const [showClaimConfirm, setShowClaimConfirm] = useState(false);

	// Transaction flow
	const withdrawFlow = useTransactionFlow();

	// Derived values
	const withdrawVault =
		withdrawAsset === "USDC"
			? usdcVault
			: withdrawAsset === "USDT"
				? usdtVault
				: null;
	const withdrawVaultAddress = useMemo((): Address | undefined => {
		if (!withdrawAsset || withdrawAsset === "wBTC") return undefined;
		if (usePageVaultScope && pageVaultAddress)
			return pageVaultAddress as Address;
		return withdrawAsset === "USDC"
			? vaultAddresses.ernUSDC
			: vaultAddresses.ernUSDT;
	}, [
		withdrawAsset,
		usePageVaultScope,
		pageVaultAddress,
		vaultAddresses.ernUSDC,
		vaultAddresses.ernUSDT,
	]);
	const withdrawDecimals =
		withdrawAsset === "wBTC"
			? TOKEN_DECIMALS.wBTC
			: withdrawAsset
				? TOKEN_DECIMALS[withdrawAsset]
				: 6;
	const hasValidWithdrawAddresses = !withdrawAsset
		? true
		: withdrawAsset === "wBTC"
			? isAddress(vaultAddresses.ernUSDC) && isAddress(vaultAddresses.ernUSDT)
			: usePageVaultScope
				? Boolean(pageVaultAddress && isAddress(pageVaultAddress))
				: Boolean(withdrawVaultAddress && isAddress(withdrawVaultAddress));

	const effectiveBalancesLoading = usePageVaultScope
		? pageBalancesLoading
		: isLoadingBalances;

	// Lock status for withdraw (V2 vaults have no per-user lock in ErnVaultV2)
	const isWithdrawLocked = useMemo(() => {
		if (withdrawAsset === "wBTC") return false;
		if (usePageVaultScope && pageVaultVersion === 2) return false;
		if (usePageVaultScope && pageVaultVersion === 1) return pageV1IsLocked;
		const vault = withdrawAsset === "USDC" ? usdcVault : usdtVault;
		return vault.position?.isLocked ?? false;
	}, [
		withdrawAsset,
		usePageVaultScope,
		pageVaultVersion,
		pageV1IsLocked,
		usdcVault,
		usdtVault,
	]);

	// Unlock time remaining
	const unlockTimeRemaining = useMemo(() => {
		if (withdrawAsset === "wBTC") return 0;
		if (usePageVaultScope && pageVaultVersion === 2) return 0;
		if (usePageVaultScope && pageVaultVersion === 1) {
			const remaining = Number(pageV1UnlockTime) - now;
			return remaining > 0 ? remaining : 0;
		}
		const vault = withdrawAsset === "USDC" ? usdcVault : usdtVault;
		const unlockTime = vault.position?.unlockTime ?? 0n;
		const remaining = Number(unlockTime) - now;
		return remaining > 0 ? remaining : 0;
	}, [
		withdrawAsset,
		usePageVaultScope,
		pageVaultVersion,
		pageV1UnlockTime,
		usdcVault,
		usdtVault,
		now,
	]);

	// Get withdrawable amount for each asset (formatted for display)
	const getWithdrawableAmount = useCallback(
		(asset: WithdrawAsset): string => {
			if (
				usePageVaultScope &&
				fixedWithdrawAsset &&
				asset === fixedWithdrawAsset &&
				(asset === "USDC" || asset === "USDT")
			) {
				return formatTokenAmount(pageBalanceUnderlying, TOKEN_DECIMALS[asset]);
			}
			switch (asset) {
				case "USDC":
					return depositedUsdc;
				case "USDT":
					return depositedUsdt;
				case "wBTC":
					return earnedWbtcFormatted;
				default:
					return "0";
			}
		},
		[
			usePageVaultScope,
			fixedWithdrawAsset,
			pageBalanceUnderlying,
			depositedUsdc,
			depositedUsdt,
			earnedWbtcFormatted,
		],
	);

	// Get withdrawable amount for input field (raw, no commas)
	const getWithdrawableAmountRaw = useCallback(
		(asset: WithdrawAsset): string => {
			if (
				usePageVaultScope &&
				fixedWithdrawAsset &&
				asset === fixedWithdrawAsset &&
				(asset === "USDC" || asset === "USDT")
			) {
				return formatTokenAmountForInput(
					pageBalanceUnderlying,
					TOKEN_DECIMALS[asset],
				);
			}
			switch (asset) {
				case "USDC":
					return depositedUsdcRaw;
				case "USDT":
					return depositedUsdtRaw;
				case "wBTC":
					return earnedWbtcRaw;
				default:
					return "0";
			}
		},
		[
			usePageVaultScope,
			fixedWithdrawAsset,
			pageBalanceUnderlying,
			depositedUsdcRaw,
			depositedUsdtRaw,
			earnedWbtcRaw,
		],
	);

	// Get withdrawable amount as bigint for comparison
	const getWithdrawableAmountBigInt = useCallback(
		(asset: WithdrawAsset): bigint => {
			if (
				usePageVaultScope &&
				fixedWithdrawAsset &&
				asset === fixedWithdrawAsset &&
				(asset === "USDC" || asset === "USDT")
			) {
				return pageBalanceUnderlying;
			}
			switch (asset) {
				case "USDC":
					return usdcVault.position?.balance ?? 0n;
				case "USDT":
					return usdtVault.position?.balance ?? 0n;
				case "wBTC":
					return earnedWbtc;
				default:
					return 0n;
			}
		},
		[
			usePageVaultScope,
			fixedWithdrawAsset,
			pageBalanceUnderlying,
			usdcVault.position?.balance,
			usdtVault.position?.balance,
			earnedWbtc,
		],
	);

	// Check if entered amount exceeds available balance (for stablecoins only)
	const isInsufficientBalance =
		withdrawAsset &&
		withdrawAsset !== "wBTC" &&
		withdrawAmount &&
		parseTokenAmount(withdrawAmount, withdrawDecimals) >
			getWithdrawableAmountBigInt(withdrawAsset);

	// Get lock info per asset
	const getAssetLockInfo = useCallback(
		(asset: WithdrawAsset): { isLocked: boolean; timeRemaining: number } => {
			if (asset === "wBTC") return { isLocked: false, timeRemaining: 0 };
			if (
				usePageVaultScope &&
				fixedWithdrawAsset &&
				asset === fixedWithdrawAsset &&
				pageVaultVersion === 1
			) {
				const remaining = Number(pageV1UnlockTime) - now;
				return {
					isLocked: pageV1IsLocked,
					timeRemaining: remaining > 0 ? remaining : 0,
				};
			}
			if (usePageVaultScope && pageVaultVersion === 2) {
				return { isLocked: false, timeRemaining: 0 };
			}
			const vault = asset === "USDC" ? usdcVault : usdtVault;
			const unlockTime = vault.position?.unlockTime ?? 0n;
			const remaining = Number(unlockTime) - now;
			return {
				isLocked: vault.position?.isLocked ?? false,
				timeRemaining: remaining > 0 ? remaining : 0,
			};
		},
		[
			usePageVaultScope,
			fixedWithdrawAsset,
			pageVaultVersion,
			pageV1IsLocked,
			pageV1UnlockTime,
			now,
			usdcVault,
			usdtVault,
		],
	);

	// Handle withdraw (USDC/USDT)
	const handleWithdraw = useCallback(async () => {
		if (!withdrawAmount || !address || !hasValidWithdrawAddresses) return;
		if (!usePageVaultScope && !withdrawVault) return;
		if (!withdrawVaultAddress) return;

		const amount = parseTokenAmount(withdrawAmount, withdrawDecimals);
		if (amount <= 0n) return;

		// Track withdraw initiated
		trackEvent(EVENTS.WITHDRAW_INITIATED, {
			asset: withdrawAsset,
			amount: withdrawAmount,
			type: "withdrawal",
		});

		await withdrawFlow.execute({}, async () => {
			if (usePageVaultScope && pageVaultVersion === 2) {
				return writeV2Withdraw.writeContractAsync({
					address: withdrawVaultAddress,
					args: [amount, address, address],
				});
			}
			if (usePageVaultScope && pageVaultVersion === 1) {
				return writeV1Withdraw.writeContractAsync({
					address: withdrawVaultAddress,
					args: [amount],
				});
			}
			if (!withdrawVault) throw new Error("No vault");
			return withdrawVault.withdraw.writeContractAsync({
				address: withdrawVaultAddress,
				args: [amount],
			});
		});
	}, [
		withdrawAmount,
		withdrawAsset,
		address,
		withdrawVault,
		withdrawDecimals,
		withdrawVaultAddress,
		withdrawFlow,
		hasValidWithdrawAddresses,
		usePageVaultScope,
		pageVaultVersion,
		writeV1Withdraw,
		writeV2Withdraw,
	]);

	// Handle claim yield (wBTC)
	const handleClaimYield = useCallback(async () => {
		if (!address || earnedWbtc === 0n || !hasValidWithdrawAddresses) return;

		const usdcYield = usdcVault.position?.claimableYield ?? 0n;
		const usdtYield = usdtVault.position?.claimableYield ?? 0n;

		// Track yield claim initiated
		trackEvent(EVENTS.WITHDRAW_INITIATED, {
			asset: "wBTC",
			amount: earnedWbtcFormatted,
			type: "yield_claim",
		});

		await withdrawFlow.execute({}, async () => {
			if (usdcYield > 0n) {
				const usdcHash = await usdcVault.claimYield.writeContractAsync({
					address: vaultAddresses.ernUSDC,
				});
				if (usdtYield > 0n) {
					const usdtHash = await usdtVault.claimYield.writeContractAsync({
						address: vaultAddresses.ernUSDT,
					});
					return [usdcHash, usdtHash];
				}
				return usdcHash;
			}
			if (usdtYield > 0n) {
				const hash = await usdtVault.claimYield.writeContractAsync({
					address: vaultAddresses.ernUSDT,
				});
				return hash;
			}
			throw new Error("No yield to claim");
		});
	}, [
		address,
		earnedWbtc,
		earnedWbtcFormatted,
		usdcVault,
		usdtVault,
		vaultAddresses,
		withdrawFlow,
		hasValidWithdrawAddresses,
	]);

	// Claimable wBTC for the selected withdraw vault (vault detail reads page vault; V2 uses `earned`)
	const withdrawVaultClaimable = usePageVaultScope
		? pageClaimableWbtc
		: (withdrawVault?.position?.claimableYield ?? 0n);
	const withdrawVaultClaimableFormatted = formatTokenAmount(
		withdrawVaultClaimable,
		TOKEN_DECIMALS.wBTC,
		8,
	);

	// Calculate applicable fee for withdrawal amount
	// Must call hooks unconditionally - call for both vaults
	const withdrawalAmountRaw = withdrawAmount
		? parseTokenAmount(withdrawAmount, withdrawDecimals)
		: 0n;

	// Call hooks unconditionally (hooks handle enabled condition internally)
	usdcVault.useApplicableFee(withdrawalAmountRaw);
	usdtVault.useApplicableFee(withdrawalAmountRaw);

	useReadErnApplicableFee({
		address: pv,
		args:
			usePageVaultScope &&
			pageVaultVersion === 1 &&
			address &&
			withdrawalAmountRaw > 0n
				? [address, withdrawalAmountRaw]
				: undefined,
		query: {
			enabled: Boolean(
				usePageVaultScope &&
					pageVaultVersion === 1 &&
					address &&
					withdrawalAmountRaw > 0n &&
					isAddress(pageVaultAddress),
			),
		},
	});

	// Format time remaining with minutes always shown (same logic as formatTimeRemaining but always includes minutes)
	const formatTimeWithMinutes = (seconds: number): string => {
		if (seconds <= 0) return "";

		const days = Math.floor(seconds / 86400);
		const hours = Math.floor((seconds % 86400) / 3600);
		const minutes = Math.floor((seconds % 3600) / 60);

		if (days > 0) {
			// Only show hours if non-zero, but always include minutes when showing hours
			return hours > 0 ? `${days}d ${hours}h ${minutes}m` : `${days}d`;
		}
		if (hours > 0) {
			// Always show minutes when showing hours
			return `${hours}h ${minutes}m`;
		}
		return `${minutes}m`;
	};

	// Track the claimable amount at the time withdraw was initiated
	// (so we can report it when the transaction completes)
	const claimableAtWithdrawRef = useRef<{
		amount: bigint;
		formatted: string;
	} | null>(null);

	// Ern v1 withdraw(uint256) settles claimable wBTC when > 0; ErnVaultV2 withdraw(assets,receiver,owner) does not
	const v1StyleWithdrawAutoClaimsWbtc =
		withdrawAsset !== "wBTC" && (!usePageVaultScope || pageVaultVersion === 1);

	// Handle withdraw action (different for wBTC vs stablecoins)
	const handleWithdrawAction = useCallback(() => {
		if (withdrawAsset === "wBTC") {
			claimableAtWithdrawRef.current = null;
			handleClaimYield();
		} else if (
			isWithdrawLocked ||
			(v1StyleWithdrawAutoClaimsWbtc && withdrawVaultClaimable > 0n)
		) {
			claimableAtWithdrawRef.current =
				v1StyleWithdrawAutoClaimsWbtc && withdrawVaultClaimable > 0n
					? {
							amount: withdrawVaultClaimable,
							formatted: withdrawVaultClaimableFormatted,
						}
					: null;
			setShowClaimConfirm(true);
		} else {
			claimableAtWithdrawRef.current = null;
			handleWithdraw();
		}
	}, [
		withdrawAsset,
		isWithdrawLocked,
		v1StyleWithdrawAutoClaimsWbtc,
		withdrawVaultClaimable,
		withdrawVaultClaimableFormatted,
		handleClaimYield,
		handleWithdraw,
	]);

	// Handle max button
	const handleWithdrawMax = useCallback(() => {
		setWithdrawAmount(getWithdrawableAmountRaw(withdrawAsset));
	}, [withdrawAsset, getWithdrawableAmountRaw]);

	// Reset flow when asset changes (intentionally omit withdrawFlow to avoid infinite loop)
	// biome-ignore lint/correctness/useExhaustiveDependencies: reset must fire only on asset switch
	useEffect(() => {
		withdrawFlow.reset();
	}, [withdrawAsset]);

	// Handle success (only when withdraw/claim completes)
	// biome-ignore lint/correctness/useExhaustiveDependencies: fire-once on tx completion — extra deps would cause duplicate toasts/tracking
	useEffect(() => {
		if (withdrawFlow.state.status === "success" && withdrawFlow.hash) {
			const t = translations.transaction.toast;
			const explorerUrl = getExplorerTxUrl(withdrawFlow.hash, chainId);

			// Track success event
			if (withdrawAsset === "wBTC") {
				trackEvent(EVENTS.YIELD_CLAIMED, {
					asset: "wBTC",
					amount: withdrawAmount || earnedWbtcFormatted,
					tx_hash: withdrawFlow.hash,
				});
			} else {
				trackEvent(EVENTS.WITHDRAW_SUCCESS, {
					asset: withdrawAsset,
					amount: withdrawAmount,
					tx_hash: withdrawFlow.hash,
				});
			}

			const message =
				withdrawAsset === "wBTC"
					? t.claim_success.replace(
							"%{amount}",
							withdrawAmount || earnedWbtcFormatted,
						)
					: t.withdraw_success
							.replace("%{amount}", withdrawAmount)
							.replace("%{asset}", withdrawAsset ?? "");

			toast.success(
				message,
				explorerUrl
					? {
							action: {
								label: t.view_on_explorer,
								onClick: () => window.open(explorerUrl, "_blank"),
							},
						}
					: undefined,
			);

			if (withdrawAsset === "wBTC") {
				fireClaimConfetti();
			} else {
				fireWithdrawConfetti();
			}

			refetchAll();
			void queryClient.invalidateQueries({ queryKey: ["readContract"] });
			void queryClient.invalidateQueries({ queryKey: ["readContracts"] });
			const completedAmount =
				withdrawAsset === "wBTC"
					? parseFloat(earnedWbtcFormatted)
					: parseFloat(withdrawAmount);
			const completedAsset = withdrawAsset ?? "";
			const claimedAmount = claimableAtWithdrawRef.current;
			claimableAtWithdrawRef.current = null;
			setWithdrawAmount("");
			onTransactionComplete?.({
				type: withdrawAsset === "wBTC" ? "yield_claimed" : "withdraw",
				amount: completedAmount,
				asset: completedAsset,
				txHash: withdrawFlow.hash,
				claimTransaction:
					withdrawAsset !== "wBTC" && claimedAmount && claimedAmount.amount > 0n
						? {
								amount: parseFloat(claimedAmount.formatted),
								asset: "wBTC",
							}
						: undefined,
			});
		}
	}, [withdrawFlow.state.status, withdrawFlow.hash, withdrawAsset]);

	// Handle errors with animation
	// biome-ignore lint/correctness/useExhaustiveDependencies: fire-once on error — extra deps would cause duplicate toasts
	useEffect(() => {
		if (withdrawFlow.isError && withdrawFlow.errorKey) {
			if (withdrawFlow.errorKey !== "user_rejected") {
				trackEvent(EVENTS.WITHDRAW_FAILED, {
					asset: withdrawAsset,
					amount: withdrawAmount || earnedWbtcFormatted,
					error: withdrawFlow.errorKey,
					type: withdrawAsset === "wBTC" ? "yield_claim" : "withdrawal",
				});
			}

			const errorMessage =
				errorTranslations[withdrawFlow.errorKey as keyof ErrorTranslations];
			if (errorMessage && withdrawFlow.errorKey !== "user_rejected") {
				toast.error(translations.transaction.toast.transaction_failed, {
					description: errorMessage,
				});
			}
		}
	}, [withdrawFlow.isError, withdrawFlow.errorKey]);

	// Button content based on state
	const getButtonContent = () => {
		const t = translations.transaction;

		if (withdrawFlow.isWaitingSignature) {
			return (
				<>
					<SpinnerGap className="mr-2 size-4 animate-spin" />
					{t.confirm_in_wallet}
				</>
			);
		}

		if (withdrawFlow.isConfirming) {
			return (
				<>
					<SpinnerGap className="mr-2 size-4 animate-spin" />
					{t.processing}
				</>
			);
		}

		if (withdrawFlow.isSuccess) {
			return (
				<>
					<Check className="mr-2 size-4" />
					{withdrawAsset === "wBTC" ? t.claimed : t.withdrawn}
				</>
			);
		}

		if (withdrawFlow.isError) {
			return (
				<>
					<WarningCircle className="mr-2 size-4" />
					{t.try_again}
				</>
			);
		}

		if (!withdrawAsset) {
			return translations.withdraw.select_asset;
		}

		// For wBTC, show "Claim All wBTC" since contract only supports full claim
		if (withdrawAsset === "wBTC") {
			return translations.withdraw.claim_all_button;
		}

		return translations.withdraw.button.replace("%{asset}", withdrawAsset);
	};

	const buttonVariant =
		withdrawFlow.isSuccess || withdrawFlow.isError || withdrawAsset === "wBTC"
			? "solid"
			: "soft";
	const buttonColorScheme = withdrawFlow.isSuccess
		? "primary"
		: withdrawFlow.isError
			? "destructive"
			: withdrawAsset === "wBTC"
				? "primary"
				: "secondary";

	// Error message
	const withdrawError = withdrawFlow.errorKey
		? errorTranslations[withdrawFlow.errorKey as keyof ErrorTranslations]
		: null;
	const addressError = !hasValidWithdrawAddresses
		? errorTranslations.address_cannot_be_zero
		: null;

	const withdrawAssets: Exclude<WithdrawAsset, null>[] = [
		"USDC",
		"USDT",
		"wBTC",
	];

	const wbtcUsdFormatted = useMemo(() => {
		if (withdrawAsset !== "wBTC") return null;
		const usdValue = toUsd(parseFormattedNumber(earnedWbtcFormatted), "wBTC");
		return new Intl.NumberFormat("en-US", {
			style: "currency",
			currency: "USD",
		}).format(usdValue);
	}, [withdrawAsset, earnedWbtcFormatted, toUsd]);

	const body = (
		<>
			{!isConnected ? (
				<div className="space-y-3 sm:space-y-4">
					<div className="rounded-lg bg-muted/30 p-3">
						<Skeleton className="mb-2 h-3 w-28" />
						{fixedWithdrawAsset ? (
							<Skeleton className="h-7 w-48" />
						) : (
							<div className="grid grid-cols-3 gap-2">
								{["USDC", "USDT", "wBTC"].map((asset) => (
									<div key={asset} className="rounded-md bg-card px-2 py-1.5">
										<p className="text-xs text-muted-foreground">{asset}</p>
										<Skeleton className="mt-1 h-5 w-full" />
									</div>
								))}
							</div>
						)}
					</div>
					{/* Amount input skeleton */}
					<div className="space-y-2">
						<div className="flex items-center justify-between">
							<Skeleton className="h-3 w-28" />
							<Skeleton className="h-3 w-16" />
						</div>
						<Skeleton className="h-10 w-full" />
					</div>
					{/* Submit button skeleton */}
					<Skeleton className="h-11 w-full" />
				</div>
			) : (
				<>
					{fixedWithdrawAsset && variant !== "embedded" && (
						<div className="rounded-lg bg-muted/30 p-3">
							<Eyebrow as="p" className="mb-2">
								{translations.withdraw.available_balances}
							</Eyebrow>
							{effectiveBalancesLoading ? (
								<Skeleton className="h-7 w-48" />
							) : (
								(() => {
									const asset = fixedWithdrawAsset;
									const amount = getWithdrawableAmount(asset);
									const lockInfo = getAssetLockInfo(asset);
									const hasBalance = parseFloat(amount) > 0;
									const vault = asset === "USDC" ? usdcVault : usdtVault;
									const assetFeePercent = lockInfo.isLocked
										? usePageVaultScope && pageVaultVersion === 1
											? Number(pageV1WithdrawFeeBps) / 100
											: Number(vault.vaultState?.withdrawFee ?? 0n) / 100
										: 0;
									return (
										<>
											<p className="text-lg font-semibold tabular-nums">
												{amount} {asset}
											</p>
											{lockInfo.isLocked && hasBalance && (
												<div className="mt-1 flex items-center gap-1">
													<p className="text-[10px] text-foreground">
														{formatTimeRemaining(lockInfo.timeRemaining)}
													</p>
													<Tooltip>
														<TooltipTrigger>
															<Info className="size-2.5 cursor-help text-foreground" />
														</TooltipTrigger>
														<TooltipContent>
															<p className="max-w-xs">
																{translations.transaction.fee_warning_prefix.replace(
																	"%{fee}",
																	`${assetFeePercent}%`,
																)}{" "}
																{translations.transaction.fee_warning_suffix}
															</p>
														</TooltipContent>
													</Tooltip>
												</div>
											)}
										</>
									);
								})()
							)}
						</div>
					)}

					{!fixedWithdrawAsset && (
						<div className="rounded-lg bg-muted/30 p-3">
							<div className="mb-2 flex items-center justify-between">
								<p className="text-xs font-medium text-muted-foreground">
									{translations.withdraw.available_balances}
								</p>
								{props.ramp_swaps_enabled && props.ramp_sell_enabled && (
									<Link
										href={`${localizedPath("/swaps", currentLocale)}?trade=sell`}
										className="text-xs font-medium text-primary hover:underline cursor-pointer"
									>
										{translations.withdraw.sell}
									</Link>
								)}
							</div>
							<div className="grid grid-cols-3 gap-2">
								{withdrawAssets.map((asset) => {
									const amount = getWithdrawableAmount(asset);
									const isSelected = withdrawAsset === asset;
									const lockInfo = getAssetLockInfo(asset);
									const hasBalance = parseFloat(amount) > 0;
									const assetFeePercent =
										asset !== "wBTC" && lockInfo.isLocked
											? (() => {
													const vault =
														asset === "USDC" ? usdcVault : usdtVault;
													const feeBps = vault.vaultState?.withdrawFee ?? 0n;
													return Number(feeBps) / 100;
												})()
											: 0;
									return (
										<button
											key={asset}
											type="button"
											onClick={() => setSelectedWithdrawAsset(asset)}
											disabled={withdrawFlow.isPending}
											aria-pressed={isSelected}
											className={`cursor-pointer rounded-md bg-card px-2 py-1.5 text-left transition-colors ${
												isSelected
													? asset === "wBTC"
														? "ring-1 ring-primary"
														: "ring-1 ring-foreground"
													: "hover:bg-card-hover hover:shadow-card-hover"
											} ${withdrawFlow.isPending ? "opacity-50" : ""}`}
										>
											<div className="flex items-center justify-between">
												<p className="text-xs text-muted-foreground">{asset}</p>
											</div>
											{effectiveBalancesLoading ? (
												<Skeleton className="h-5 w-full" />
											) : (
												<>
													<p
														className={`text-sm font-semibold tabular-nums ${isSelected && asset === "wBTC" ? "text-primary" : ""}`}
													>
														{amount}
													</p>
													{asset === "wBTC" &&
														isSelected &&
														wbtcUsdFormatted && (
															<p className="text-xs text-muted-foreground tabular-nums">
																{wbtcUsdFormatted}
															</p>
														)}
													{lockInfo.isLocked && hasBalance && (
														<div className="flex items-center gap-1">
															<p className="text-[10px] text-foreground">
																{formatTimeRemaining(lockInfo.timeRemaining)}
															</p>
															<Tooltip>
																<TooltipTrigger>
																	<Info className="size-2.5 cursor-help text-foreground" />
																</TooltipTrigger>
																<TooltipContent>
																	<p className="max-w-xs">
																		{translations.transaction.fee_warning_prefix.replace(
																			"%{fee}",
																			`${assetFeePercent}%`,
																		)}{" "}
																		{
																			translations.transaction
																				.fee_warning_suffix
																		}
																	</p>
																</TooltipContent>
															</Tooltip>
														</div>
													)}
												</>
											)}
										</button>
									);
								})}
							</div>
						</div>
					)}

					{/* Error message */}
					{addressError && (
						<div className="flex items-center gap-2 rounded-lg bg-destructive/10 px-3 py-2 text-xs text-destructive">
							<WarningCircle className="size-3.5" />
							<span>{addressError}</span>
						</div>
					)}
					{withdrawError && !addressError && (
						<div className="flex items-center gap-2 rounded-lg bg-destructive/10 px-3 py-2 text-xs text-destructive">
							<WarningCircle className="size-3.5" />
							<span>{withdrawError}</span>
						</div>
					)}

					{/* Amount input - hidden for wBTC since contract only supports full claim */}
					{withdrawAsset !== "wBTC" &&
						(variant === "embedded" ? (
							<div className="flex flex-1 flex-col items-center gap-2">
								<Input
									id="withdraw-amount"
									type="text"
									inputMode="decimal"
									placeholder="0.00"
									value={
										withdrawAmount === ""
											? ""
											: formatDisplayAmount(withdrawAmount)
									}
									onChange={(e) => {
										const v = sanitizeDecimalInput(e.target.value);
										if (v === "" || Number(v) >= 0) setWithdrawAmount(v);
									}}
									disabled={withdrawFlow.isPending}
									variant="amount"
								/>
								<div className="flex items-center justify-center gap-2">
									<span className="text-sm tabular-nums text-muted-foreground">
										{effectiveBalancesLoading ? (
											<Skeleton className="inline-block h-4 w-24" />
										) : withdrawAsset ? (
											`${getWithdrawableAmount(withdrawAsset)} ${withdrawAsset}`
										) : null}
									</span>
									<Button
										variant="ghost"
										size="sm"
										className="h-6 text-xs font-medium text-primary hover:text-primary"
										onClick={handleWithdrawMax}
										disabled={withdrawFlow.isPending}
									>
										{translations.withdraw.max}
									</Button>
								</div>
								{isInsufficientBalance && (
									<p className="text-center text-xs text-destructive">
										{errorTranslations.vault_insufficient_balance}
									</p>
								)}
							</div>
						) : (
							<div className="space-y-2">
								<div className="flex items-center justify-between">
									<Label
										htmlFor="withdraw-amount"
										className="text-xs font-medium"
									>
										{translations.withdraw.amount_to_withdraw}
									</Label>
									<span className="text-xs text-muted-foreground">
										{effectiveBalancesLoading ? (
											<Skeleton className="inline-block h-3 w-16" />
										) : withdrawAsset ? (
											`${getWithdrawableAmount(withdrawAsset)} ${withdrawAsset}`
										) : null}
									</span>
								</div>
								<div className="relative">
									<Input
										id="withdraw-amount"
										type="text"
										inputMode="decimal"
										placeholder="0.00"
										value={
											withdrawAmount === ""
												? ""
												: formatDisplayAmount(withdrawAmount)
										}
										onChange={(e) => {
											const v = sanitizeDecimalInput(e.target.value);
											if (v === "" || Number(v) >= 0) setWithdrawAmount(v);
										}}
										disabled={withdrawFlow.isPending}
										className={`pr-16 tabular-nums ${isInsufficientBalance ? "border-destructive" : ""}`}
									/>
									<Button
										variant="ghost"
										size="sm"
										className="absolute right-1 top-1/2 h-6 -translate-y-1/2 text-xs font-medium text-muted-foreground hover:text-foreground"
										onClick={handleWithdrawMax}
										disabled={withdrawFlow.isPending}
									>
										{translations.withdraw.max}
									</Button>
								</div>
								{isInsufficientBalance && (
									<p className="text-xs text-destructive">
										{errorTranslations.vault_insufficient_balance}
									</p>
								)}
							</div>
						))}

					{/* Submit button — pinned to bottom in embedded mode */}
					<div
						className={
							variant === "embedded" ? "mt-auto" : "space-y-3 sm:space-y-4"
						}
					>
						<Button
							variant={buttonVariant}
							colorScheme={buttonColorScheme}
							className={`w-full ${
								isWithdrawLocked && withdrawAsset !== "wBTC"
									? "text-warning-foreground hover:bg-warning/10"
									: ""
							}`}
							size="default"
							onClick={
								withdrawFlow.isError ? withdrawFlow.reset : handleWithdrawAction
							}
							disabled={
								withdrawFlow.isPending ||
								!withdrawAsset ||
								(!withdrawFlow.isError &&
									withdrawAsset !== "wBTC" &&
									parseTokenAmount(withdrawAmount, withdrawDecimals) <= 0n) ||
								(withdrawAsset === "wBTC" && earnedWbtc === 0n) ||
								isWrongNetwork ||
								!hasValidWithdrawAddresses ||
								!!isInsufficientBalance
							}
						>
							{getButtonContent()}
						</Button>
					</div>

					{/* Confirm dialog when withdraw has applicable fee or would auto-claim wBTC */}
					<ClaimConfirmDialog
						open={showClaimConfirm}
						onOpenChange={setShowClaimConfirm}
						onConfirm={() => {
							setShowClaimConfirm(false);
							handleWithdraw();
						}}
						action="withdraw"
						asset={withdrawAsset ?? ""}
						wbtcAmount={withdrawVaultClaimableFormatted}
						translations={translations.transaction.confirm_claim}
						feeInfo={
							isWithdrawLocked && withdrawAsset !== "wBTC"
								? {
										timeRemaining: formatTimeWithMinutes(unlockTimeRemaining),
									}
								: undefined
						}
						showRewardsDescription={
							v1StyleWithdrawAutoClaimsWbtc && withdrawVaultClaimable > 0n
						}
					/>
				</>
			)}
		</>
	);

	if (variant === "embedded") {
		return <div className="flex flex-1 flex-col gap-5 sm:gap-6">{body}</div>;
	}

	return (
		<Card>
			<CardHeader className="pb-3 sm:pb-4">
				<div className="flex items-center gap-2">
					<ArrowLineUp className="size-4 text-muted-foreground sm:size-5" />
					<CardTitle className="text-base sm:text-lg">
						{fixedWithdrawAsset
							? `${translations.withdraw.title} ${fixedWithdrawAsset}`
							: translations.withdraw.title}
					</CardTitle>
				</div>
				<CardDescription className="text-sm">
					{translations.withdraw.description}
				</CardDescription>
			</CardHeader>
			<CardContent className="space-y-3 sm:space-y-4">{body}</CardContent>
		</Card>
	);
}
