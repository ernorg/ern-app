"use client";

import { usePage } from "@inertiajs/react";
import {
	ArrowLineDown,
	Check,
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
	Checkbox,
	Input,
	Label,
	Skeleton,
} from "ui";
import { type Address, isAddress, zeroAddress } from "viem";
import { useAccount, useReadContract } from "wagmi";
import { AuditBadge } from "@/components/audit-badge";
import { pulseElement } from "@/lib/animations";
import { fireDepositConfetti } from "@/lib/confetti";
import { getExplorerTxUrl } from "@/lib/explorer-urls";
import { formatDisplayAmount, sanitizeDecimalInput } from "@/lib/format-amount";
import { EVENTS, trackEvent } from "@/lib/posthog";
import type {
	BrandTranslations,
	DepositWithdrawTranslations,
	ErrorTranslations,
	SharedProps,
} from "@/lib/types";
import {
	type ErnTokenAddresses,
	type ErnVaultAddresses,
	formatTokenAmount,
	formatTokenAmountForInput,
	parseTokenAmount,
	TOKEN_DECIMALS,
	useNetworkCheck,
	useTokenBalance,
	useTransactionFlow,
} from "@/onchain";
import { useVaults } from "@/onchain/vault-context";
import {
	ernAbi,
	ernVaultV2Abi,
	useWriteErnDeposit,
	useWriteErnVaultV2DepositWithOpts,
} from "@/wagmi.generated";
import { ClaimConfirmDialog } from "./claim-confirm-dialog";

type DepositAsset = "USDC" | "USDT";

export interface TransactionCompletedDetails {
	type: "deposit" | "withdraw" | "yield_claimed";
	amount: number;
	asset: string;
	txHash: string;
	/** Secondary claim transaction triggered by this deposit/withdraw */
	claimTransaction?: {
		amount: number;
		asset: string;
	};
}

interface DepositCardProps {
	translations: DepositWithdrawTranslations;
	errorTranslations: ErrorTranslations;
	vaultAddresses: ErnVaultAddresses;
	tokenAddresses: ErnTokenAddresses;
	onTransactionComplete?: (details: TransactionCompletedDetails) => void;
	/** Renders form only (no card chrome); for use inside a dialog */
	variant?: "card" | "embedded";
	/** When set (e.g. vault detail page), hide asset picker and only deposit this stablecoin */
	fixedDepositAsset?: DepositAsset;
	/** Vault detail: on-chain vault proxy this page is for (Contract#address, not VITE_ERN_USDC_ADDRESS) */
	pageVaultAddress?: Address;
	/** 1 = Ern, 2 = ErnVaultV2 */
	pageVaultVersion?: 1 | 2;
	/** Underlying ERC20 for that vault (from API); else tokenAddresses by asset */
	pageUnderlyingTokenAddress?: Address;
}

/**
 * Deposit card component for depositing USDC/USDT into Ern vaults
 */
export function DepositCard({
	translations,
	errorTranslations,
	vaultAddresses,
	tokenAddresses,
	onTransactionComplete,
	variant = "card",
	fixedDepositAsset,
	pageVaultAddress,
	pageVaultVersion,
	pageUnderlyingTokenAddress,
}: DepositCardProps) {
	const { isConnected, address } = useAccount();
	const { props } = usePage<
		SharedProps & { translations: { brand: BrandTranslations } }
	>();
	const { isWrongNetwork, chainId } = useNetworkCheck();
	const queryClient = useQueryClient();
	const {
		usdcVault,
		usdtVault,
		usdcToken,
		usdtToken,
		isLoading: isLoadingBalances,
	} = useVaults();

	const writeV1Deposit = useWriteErnDeposit();
	const writeV2DepositWithOpts = useWriteErnVaultV2DepositWithOpts();

	// Refs for animations
	const maxButtonRef = useRef<HTMLButtonElement>(null);

	// Local state (picker only when `fixedDepositAsset` is unset)
	const [selectedDepositAsset, setSelectedDepositAsset] =
		useState<DepositAsset>("USDC");
	const depositAsset = fixedDepositAsset ?? selectedDepositAsset;
	const [depositAmount, setDepositAmount] = useState("");
	const [showClaimConfirm, setShowClaimConfirm] = useState(false);
	/** V2 only: depositWithOpts can claim rewards in the same tx; V1 deposit always settles claimable yield when > 0 */
	const [claimWbtcOnDeposit, setClaimWbtcOnDeposit] = useState(false);

	// Transaction flow
	const depositFlow = useTransactionFlow();

	const usePageVaultScope =
		!!fixedDepositAsset &&
		!!pageVaultAddress &&
		isAddress(pageVaultAddress) &&
		(pageVaultVersion === 1 || pageVaultVersion === 2);

	// fixedDepositAsset signals "vault detail page" — if the page-scope props
	// are malformed we must NOT silently fall back to the global vault addresses.
	const pageScopeInvalid = !!fixedDepositAsset && !usePageVaultScope;

	const fallbackTokenAddress = useMemo(
		() => (depositAsset === "USDC" ? tokenAddresses.usdc : tokenAddresses.usdt),
		[depositAsset, tokenAddresses.usdc, tokenAddresses.usdt],
	);

	const configuredUnderlyingToken = useMemo(() => {
		if (pageUnderlyingTokenAddress && isAddress(pageUnderlyingTokenAddress)) {
			return pageUnderlyingTokenAddress;
		}
		return fallbackTokenAddress;
	}, [pageUnderlyingTokenAddress, fallbackTokenAddress]);

	const pageAssetReadEnabled =
		usePageVaultScope && pageVaultVersion === 2 && !!pageVaultAddress;
	const {
		data: pageVaultAssetAddress,
		isFetched: pageVaultAssetFetched,
		isError: pageVaultAssetError,
		refetch: refetchPageVaultAsset,
	} = useReadContract({
		address: pageVaultAddress ?? zeroAddress,
		abi: ernVaultV2Abi,
		functionName: "asset",
		query: {
			enabled: pageAssetReadEnabled,
			staleTime: 60_000,
		},
	});
	const pageScopedV2Error =
		pageVaultAssetFetched &&
		(pageVaultAssetError ||
			typeof pageVaultAssetAddress !== "string" ||
			!isAddress(pageVaultAssetAddress));
	const pageScopedV2Ready =
		!usePageVaultScope ||
		pageVaultVersion !== 2 ||
		(!pageScopedV2Error && pageVaultAssetFetched);

	const resolvedUnderlyingToken = useMemo(() => {
		// For V2 page-scoped deposits, always prefer on-chain `asset()` when available.
		if (
			usePageVaultScope &&
			pageVaultVersion === 2 &&
			typeof pageVaultAssetAddress === "string" &&
			isAddress(pageVaultAssetAddress)
		) {
			return pageVaultAssetAddress as Address;
		}
		return configuredUnderlyingToken;
	}, [
		usePageVaultScope,
		pageVaultVersion,
		pageVaultAssetAddress,
		configuredUnderlyingToken,
	]);

	const pageScopedToken = useTokenBalance({
		tokenAddress: usePageVaultScope ? resolvedUnderlyingToken : zeroAddress,
		spenderAddress: usePageVaultScope ? pageVaultAddress : zeroAddress,
		enabled:
			usePageVaultScope &&
			isAddress(resolvedUnderlyingToken) &&
			isAddress(pageVaultAddress),
		knownDecimals: fixedDepositAsset
			? TOKEN_DECIMALS[fixedDepositAsset]
			: undefined,
	});

	const pageClaimV2Enabled =
		usePageVaultScope &&
		pageVaultVersion === 2 &&
		!!pageVaultAddress &&
		!!address &&
		isConnected;
	const {
		data: pageEarnedV2,
		isFetched: pageEarnedV2Fetched,
		isError: pageEarnedV2Error,
		refetch: refetchPageEarnedV2,
	} = useReadContract({
		address: pageVaultAddress ?? zeroAddress,
		abi: ernVaultV2Abi,
		functionName: "earned",
		args: address ? [address] : undefined,
		query: {
			enabled: pageClaimV2Enabled,
			staleTime: 30_000,
		},
	});

	const pageClaimV1Enabled =
		usePageVaultScope &&
		pageVaultVersion === 1 &&
		!!pageVaultAddress &&
		!!address &&
		isConnected;
	const {
		data: pageClaimableV1,
		isFetched: pageClaimableV1Fetched,
		isError: pageClaimableV1Error,
		refetch: refetchPageClaimableV1,
	} = useReadContract({
		address: pageVaultAddress ?? zeroAddress,
		abi: ernAbi,
		functionName: "claimableYield",
		args: address ? [address] : undefined,
		query: {
			enabled: pageClaimV1Enabled,
			staleTime: 30_000,
		},
	});

	const pageClaimReadsSettled =
		!usePageVaultScope ||
		((pageClaimV2Enabled ? pageEarnedV2Fetched : true) &&
			(pageClaimV1Enabled ? pageClaimableV1Fetched : true));

	const pageClaimReadError =
		(pageClaimV2Enabled && pageEarnedV2Error) ||
		(pageClaimV1Enabled && pageClaimableV1Error);

	const handleRetryClaimReads = useCallback(() => {
		if (pageClaimV2Enabled && pageEarnedV2Error) void refetchPageEarnedV2();
		if (pageClaimV1Enabled && pageClaimableV1Error)
			void refetchPageClaimableV1();
	}, [
		pageClaimV2Enabled,
		pageEarnedV2Error,
		refetchPageEarnedV2,
		pageClaimV1Enabled,
		pageClaimableV1Error,
		refetchPageClaimableV1,
	]);

	// Derived values
	const contextToken = depositAsset === "USDC" ? usdcToken : usdtToken;
	const activeVault = depositAsset === "USDC" ? usdcVault : usdtVault;
	const activeToken = usePageVaultScope ? pageScopedToken : contextToken;
	const decimals = TOKEN_DECIMALS[depositAsset];
	const depositVaultAddress = usePageVaultScope
		? (pageVaultAddress as Address)
		: depositAsset === "USDC"
			? vaultAddresses.ernUSDC
			: vaultAddresses.ernUSDT;
	const depositTokenAddress = usePageVaultScope
		? resolvedUnderlyingToken
		: depositAsset === "USDC"
			? tokenAddresses.usdc
			: tokenAddresses.usdt;
	const hasValidDepositAddresses =
		!pageScopeInvalid &&
		pageScopedV2Ready &&
		isAddress(depositVaultAddress) &&
		isAddress(depositTokenAddress);

	const walletBalanceLoading = usePageVaultScope
		? pageScopedToken.isLoading
		: isLoadingBalances;

	// Wallet balance in human-readable format
	const walletBalance = activeToken.balance
		? formatTokenAmount(activeToken.balance.balance, decimals)
		: "0";

	// Check if entered amount exceeds balance
	const isInsufficientBalance =
		depositAmount &&
		activeToken.balance &&
		parseTokenAmount(depositAmount, decimals) > activeToken.balance.balance;

	// Check if approval is needed for the entered amount
	const needsApproval =
		depositAmount &&
		activeToken.balance &&
		parseTokenAmount(depositAmount, decimals) >
			(activeToken.balance.allowance ?? 0n);

	const pageClaimableRaw = useMemo(() => {
		if (!usePageVaultScope) return 0n;
		if (pageVaultVersion === 2) {
			if (!pageEarnedV2Fetched || pageEarnedV2Error) return undefined;
			return (pageEarnedV2 as bigint | undefined) ?? 0n;
		}
		if (!pageClaimableV1Fetched || pageClaimableV1Error) return undefined;
		return (pageClaimableV1 as bigint | undefined) ?? 0n;
	}, [
		usePageVaultScope,
		pageVaultVersion,
		pageEarnedV2,
		pageEarnedV2Fetched,
		pageEarnedV2Error,
		pageClaimableV1,
		pageClaimableV1Fetched,
		pageClaimableV1Error,
	]);
	const activeVaultClaimable = usePageVaultScope
		? (pageClaimableRaw ?? 0n)
		: (activeVault.position?.claimableYield ?? 0n);
	const activeVaultClaimableFormatted = formatTokenAmount(
		activeVaultClaimable,
		TOKEN_DECIMALS.wBTC,
		8,
	);

	const showClaimWbtcCheckbox =
		usePageVaultScope &&
		pageVaultVersion === 2 &&
		pageClaimReadsSettled &&
		activeVaultClaimable > 0n;

	// Handle deposit
	const handleDeposit = useCallback(async () => {
		if (!depositAmount || !address || !hasValidDepositAddresses) return;

		const amount = parseTokenAmount(depositAmount, decimals);
		if (amount <= 0n) return;
		const currentAllowance = activeToken.balance?.allowance ?? 0n;

		if (usePageVaultScope && pageVaultVersion === 2) {
			claimableAtDepositRef.current =
				claimWbtcOnDeposit && activeVaultClaimable > 0n
					? {
							amount: activeVaultClaimable,
							formatted: activeVaultClaimableFormatted,
						}
					: null;
		} else if (activeVaultClaimable > 0n) {
			claimableAtDepositRef.current = {
				amount: activeVaultClaimable,
				formatted: activeVaultClaimableFormatted,
			};
		} else {
			claimableAtDepositRef.current = null;
		}

		// Track deposit initiated
		trackEvent(EVENTS.DEPOSIT_INITIATED, {
			asset: depositAsset,
			amount: depositAmount,
		});

		await depositFlow.execute(
			{
				tokenAddress: depositTokenAddress,
				spenderAddress: depositVaultAddress,
				currentAllowance,
				requiredAmount: amount,
			},
			async () => {
				if (usePageVaultScope && pageVaultVersion === 2) {
					return writeV2DepositWithOpts.writeContractAsync({
						address: depositVaultAddress,
						args: [
							amount,
							{
								claimRewards: claimWbtcOnDeposit && activeVaultClaimable > 0n,
								providerRatios: [],
							},
						],
					});
				}
				if (usePageVaultScope && pageVaultVersion === 1) {
					return writeV1Deposit.writeContractAsync({
						address: depositVaultAddress,
						args: [amount],
					});
				}
				return activeVault.deposit.writeContractAsync({
					address: depositVaultAddress,
					args: [amount],
				});
			},
		);
	}, [
		depositAmount,
		depositAsset,
		address,
		decimals,
		activeToken,
		depositTokenAddress,
		depositVaultAddress,
		depositFlow,
		activeVault,
		hasValidDepositAddresses,
		usePageVaultScope,
		pageVaultVersion,
		writeV1Deposit,
		writeV2DepositWithOpts,
		claimWbtcOnDeposit,
		activeVaultClaimable,
		activeVaultClaimableFormatted,
	]);

	// V2 vault detail: user opts in via checkbox (depositWithOpts). V1 / legacy: yield is settled in deposit(uint256) when claimable > 0 — confirm dialog.
	const handleDepositClick = useCallback(() => {
		if (!pageClaimReadsSettled) return;

		const v2PageHasClaimable =
			usePageVaultScope && pageVaultVersion === 2 && activeVaultClaimable > 0n;
		if (v2PageHasClaimable) {
			handleDeposit();
			return;
		}
		if (activeVaultClaimable > 0n) {
			claimableAtDepositRef.current = {
				amount: activeVaultClaimable,
				formatted: activeVaultClaimableFormatted,
			};
			setShowClaimConfirm(true);
		} else {
			claimableAtDepositRef.current = null;
			handleDeposit();
		}
	}, [
		pageClaimReadsSettled,
		usePageVaultScope,
		pageVaultVersion,
		activeVaultClaimable,
		activeVaultClaimableFormatted,
		handleDeposit,
	]);

	// Handle max button
	const handleDepositMax = useCallback(() => {
		if (activeToken.balance) {
			setDepositAmount(
				formatTokenAmountForInput(activeToken.balance.balance, decimals),
			);
		}
	}, [activeToken.balance, decimals]);

	// Reset flow when asset changes (intentionally omit depositFlow to avoid infinite loop)
	// biome-ignore lint/correctness/useExhaustiveDependencies: reset must fire only on asset switch
	useEffect(() => {
		depositFlow.reset();
	}, [depositAsset]);

	// biome-ignore lint/correctness/useExhaustiveDependencies: reset with asset switch only
	useEffect(() => {
		setClaimWbtcOnDeposit(false);
	}, [depositAsset]);

	// Track the claimable amount at the time deposit was initiated
	// (so we can report it when the transaction completes)
	const claimableAtDepositRef = useRef<{
		amount: bigint;
		formatted: string;
	} | null>(null);

	// Handle success (only when deposit completes, not approval)
	// biome-ignore lint/correctness/useExhaustiveDependencies: fire-once on tx completion — extra deps would cause duplicate toasts/tracking
	useEffect(() => {
		if (depositFlow.state.status === "success" && depositFlow.hash) {
			const t = translations.transaction.toast;
			const explorerUrl = getExplorerTxUrl(depositFlow.hash, chainId);

			// Track deposit success
			trackEvent(EVENTS.DEPOSIT_SUCCESS, {
				asset: depositAsset,
				amount: depositAmount,
				tx_hash: depositFlow.hash,
			});

			toast.success(
				t.deposit_success
					.replace("%{amount}", depositAmount)
					.replace("%{asset}", depositAsset),
				explorerUrl
					? {
							action: {
								label: t.view_on_explorer,
								onClick: () => window.open(explorerUrl, "_blank"),
							},
						}
					: undefined,
			);

			fireDepositConfetti();
			void queryClient.invalidateQueries({ queryKey: ["readContract"] });
			void queryClient.invalidateQueries({ queryKey: ["readContracts"] });
			const completedAmount = depositAmount;
			const claimedAmount = claimableAtDepositRef.current;
			claimableAtDepositRef.current = null;
			setDepositAmount("");
			onTransactionComplete?.({
				type: "deposit",
				amount: parseFloat(completedAmount),
				asset: depositAsset,
				txHash: depositFlow.hash,
				// Include claim transaction if wBTC was auto-claimed
				claimTransaction:
					claimedAmount && claimedAmount.amount > 0n
						? {
								amount: parseFloat(claimedAmount.formatted),
								asset: "wBTC",
							}
						: undefined,
			});
		}
	}, [depositFlow.state.status, depositFlow.hash]);

	// Handle errors with animation
	// biome-ignore lint/correctness/useExhaustiveDependencies: fire-once on error — extra deps would cause duplicate toasts/tracking
	useEffect(() => {
		if (depositFlow.isError && depositFlow.errorKey) {
			// Track deposit failure (except user rejections)
			if (depositFlow.errorKey !== "user_rejected") {
				trackEvent(EVENTS.DEPOSIT_FAILED, {
					asset: depositAsset,
					amount: depositAmount,
					error: depositFlow.errorKey,
				});
			}

			const errorMessage =
				errorTranslations[depositFlow.errorKey as keyof ErrorTranslations];
			if (errorMessage && depositFlow.errorKey !== "user_rejected") {
				toast.error(translations.transaction.toast.transaction_failed, {
					description: errorMessage,
				});
			}
		}
	}, [depositFlow.isError, depositFlow.errorKey]);

	// Pulse max button if insufficient balance
	useEffect(() => {
		if (isInsufficientBalance) {
			pulseElement(maxButtonRef.current);
		}
	}, [isInsufficientBalance]);

	// Button content based on state
	const getButtonContent = () => {
		const t = translations.transaction;

		if (depositFlow.isWaitingSignature) {
			return (
				<>
					<SpinnerGap className="mr-2 size-4 animate-spin" />
					{t.confirm_in_wallet}
				</>
			);
		}

		if (depositFlow.isConfirming) {
			return (
				<>
					<SpinnerGap className="mr-2 size-4 animate-spin" />
					{t.processing}
				</>
			);
		}

		if (depositFlow.isSuccess) {
			return (
				<>
					<Check className="mr-2 size-4" />
					{t.deposited}
				</>
			);
		}

		if (depositFlow.isError) {
			return (
				<>
					<WarningCircle className="mr-2 size-4" />
					{t.try_again}
				</>
			);
		}

		if (depositFlow.state.status === "needs-approval") {
			return t.approve.replace("%{asset}", depositAsset);
		}

		if (depositFlow.state.status === "checking-allowance") {
			return (
				<>
					<SpinnerGap className="mr-2 size-4 animate-spin" />
					{t.checking}
				</>
			);
		}

		// Show "Approve" button when allowance is insufficient for entered amount
		if (needsApproval && !isInsufficientBalance) {
			return t.approve.replace("%{asset}", depositAsset);
		}

		return translations.deposit.button.replace("%{asset}", depositAsset);
	};

	const isApproveState =
		depositFlow.state.status === "needs-approval" ||
		depositFlow.state.status === "checking-allowance" ||
		(needsApproval && !isInsufficientBalance);
	const buttonColorScheme = depositFlow.isError
		? "destructive"
		: isApproveState
			? "secondary"
			: "primary";

	// Error message
	const depositError = depositFlow.errorKey
		? errorTranslations[depositFlow.errorKey as keyof ErrorTranslations]
		: null;
	const addressError = !hasValidDepositAddresses
		? errorTranslations.address_cannot_be_zero
		: null;

	const depositAssets: DepositAsset[] = ["USDC", "USDT"];

	const body = (
		<>
			{!isConnected ? (
				<div className="space-y-3 sm:space-y-4">
					{!fixedDepositAsset && (
						<div className="space-y-2">
							<Skeleton className="h-3 w-20" />
							<div className="flex rounded-lg bg-muted/50 p-0.5">
								<Skeleton className="h-9 flex-1 rounded-md" />
								<Skeleton className="h-9 flex-1 rounded-md" />
							</div>
						</div>
					)}
					{/* Amount input skeleton */}
					<div className="space-y-2">
						<div className="flex items-center justify-between">
							<Skeleton className="h-3 w-16" />
							<Skeleton className="h-3 w-20" />
						</div>
						<Skeleton className="h-10 w-full" />
					</div>
					{/* Submit button skeleton */}
					<Skeleton className="h-11 w-full" />
				</div>
			) : (
				<>
					{!fixedDepositAsset && (
						<div className="space-y-2">
							<Label className="text-xs font-medium">
								{translations.deposit.select_asset}
							</Label>
							<div className="flex rounded-lg bg-muted/50 p-0.5">
								{depositAssets.map((asset) => (
									<Button
										key={asset}
										type="button"
										variant="ghost"
										size="sm"
										onClick={() => setSelectedDepositAsset(asset)}
										disabled={depositFlow.isPending}
										className={`flex-1 h-9 text-sm font-medium transition-colors ${
											depositAsset === asset
												? "bg-card text-foreground"
												: "text-muted-foreground hover:text-foreground"
										}`}
									>
										{asset}
									</Button>
								))}
							</div>
						</div>
					)}

					{/* Amount input */}
					{variant === "embedded" ? (
						<div className="flex flex-1 flex-col items-center gap-2">
							<Input
								id="deposit-amount"
								type="text"
								inputMode="decimal"
								placeholder="0.00"
								value={
									depositAmount === "" ? "" : formatDisplayAmount(depositAmount)
								}
								onChange={(e) => {
									const v = sanitizeDecimalInput(e.target.value);
									if (v === "" || Number(v) >= 0) setDepositAmount(v);
								}}
								disabled={depositFlow.isPending}
								variant="amount"
							/>
							<div className="flex items-center justify-center gap-2">
								<span className="text-sm tabular-nums text-muted-foreground">
									{walletBalanceLoading ? (
										<Skeleton className="inline-block h-4 w-24" />
									) : (
										`${walletBalance} ${depositAsset}`
									)}
								</span>
								<Button
									ref={maxButtonRef}
									variant="ghost"
									size="sm"
									className="h-6 text-xs font-medium text-primary hover:text-primary"
									onClick={handleDepositMax}
									disabled={depositFlow.isPending}
								>
									{translations.deposit.max}
								</Button>
							</div>
							{isInsufficientBalance && (
								<p className="text-center text-xs text-destructive">
									{errorTranslations.erc20_insufficient_balance}
								</p>
							)}
						</div>
					) : (
						<div className="space-y-2">
							<div className="flex items-center justify-between">
								<Label htmlFor="deposit-amount" className="text-xs font-medium">
									{translations.deposit.amount}
								</Label>
								<span className="text-xs text-muted-foreground">
									{translations.deposit.wallet}{" "}
									{walletBalanceLoading ? (
										<Skeleton className="inline-block h-3 w-16" />
									) : (
										`${walletBalance} ${depositAsset}`
									)}
								</span>
							</div>
							<div className="relative">
								<Input
									id="deposit-amount"
									type="text"
									inputMode="decimal"
									placeholder="0.00"
									value={
										depositAmount === ""
											? ""
											: formatDisplayAmount(depositAmount)
									}
									onChange={(e) => {
										const v = sanitizeDecimalInput(e.target.value);
										if (v === "" || Number(v) >= 0) setDepositAmount(v);
									}}
									disabled={depositFlow.isPending}
									className={`pr-16 tabular-nums ${isInsufficientBalance ? "border-destructive" : ""}`}
								/>
								<Button
									ref={maxButtonRef}
									variant="ghost"
									size="sm"
									className="absolute right-1 top-1/2 h-6 -translate-y-1/2 text-xs font-medium text-primary hover:text-primary"
									onClick={handleDepositMax}
									disabled={depositFlow.isPending}
								>
									{translations.deposit.max}
								</Button>
							</div>
							{isInsufficientBalance && (
								<p className="text-xs text-destructive">
									{errorTranslations.erc20_insufficient_balance}
								</p>
							)}
						</div>
					)}

					{showClaimWbtcCheckbox && (
						<div className="flex items-center gap-2.5 text-sm text-muted-foreground">
							<Checkbox
								id="claim-wbtc-deposit"
								checked={claimWbtcOnDeposit}
								onCheckedChange={(v) => setClaimWbtcOnDeposit(v === true)}
								disabled={depositFlow.isPending}
							/>
							<Label
								htmlFor="claim-wbtc-deposit"
								className="cursor-pointer font-normal text-muted-foreground"
							>
								Also claim{" "}
								<span className="font-medium tabular-nums text-foreground">
									{activeVaultClaimableFormatted} wBTC
								</span>
							</Label>
						</div>
					)}

					{/* Bottom actions — pinned to bottom in embedded mode */}
					<div
						className={
							variant === "embedded"
								? "mt-auto space-y-5 sm:space-y-6"
								: "space-y-3 sm:space-y-4"
						}
					>
						{/* Error message */}
						{addressError && (
							<div className="flex items-center gap-2 rounded-lg bg-destructive/10 px-3 py-2 text-xs text-destructive">
								<WarningCircle className="size-3.5" />
								<span>{addressError}</span>
							</div>
						)}
						{depositError && !isInsufficientBalance && !addressError && (
							<div className="flex items-center gap-2 rounded-lg bg-destructive/10 px-3 py-2 text-xs text-destructive">
								<WarningCircle className="size-3.5" />
								<span>{depositError}</span>
							</div>
						)}
						{pageClaimReadError && (
							<div className="flex items-center justify-between gap-2 rounded-lg bg-destructive/10 px-3 py-2 text-xs text-destructive">
								<div className="flex items-center gap-2">
									<WarningCircle className="size-3.5 shrink-0" />
									<span>{errorTranslations.network_error}</span>
								</div>
								<Button
									variant="ghost"
									size="sm"
									className="h-6 cursor-pointer px-2 text-xs text-destructive hover:text-destructive"
									onClick={handleRetryClaimReads}
								>
									{translations.transaction.try_again}
								</Button>
							</div>
						)}
						{usePageVaultScope &&
							pageVaultVersion === 2 &&
							pageScopedV2Error && (
								<div className="flex items-center justify-between gap-2 rounded-lg bg-destructive/10 px-3 py-2 text-xs text-destructive">
									<div className="flex items-center gap-2">
										<WarningCircle className="size-3.5 shrink-0" />
										<span>{errorTranslations.transaction_would_fail}</span>
									</div>
									<Button
										variant="ghost"
										size="sm"
										className="h-6 cursor-pointer px-2 text-xs text-destructive hover:text-destructive"
										onClick={() => void refetchPageVaultAsset()}
									>
										{translations.transaction.try_again}
									</Button>
								</div>
							)}

						{/* Submit button */}
						<Button
							className="w-full"
							size="default"
							variant="solid"
							colorScheme={buttonColorScheme}
							onClick={
								depositFlow.isError ? depositFlow.reset : handleDepositClick
							}
							disabled={
								depositFlow.isPending ||
								(!depositFlow.isError &&
									(!depositAmount ||
										parseTokenAmount(depositAmount, decimals) <= 0n)) ||
								isWrongNetwork ||
								!!isInsufficientBalance ||
								!hasValidDepositAddresses ||
								!pageClaimReadsSettled
							}
						>
							{getButtonContent()}
						</Button>
					</div>

					{/* Confirm dialog when deposit would auto-claim wBTC */}
					<ClaimConfirmDialog
						open={showClaimConfirm}
						onOpenChange={setShowClaimConfirm}
						onConfirm={() => {
							setShowClaimConfirm(false);
							handleDeposit();
						}}
						action="deposit"
						asset={depositAsset}
						wbtcAmount={activeVaultClaimableFormatted}
						translations={translations.transaction.confirm_claim}
					/>
				</>
			)}

			{variant === "card" && (
				<AuditBadge
					label={
						pageVaultVersion === 2
							? props.translations.brand.audited_by_v2
							: props.translations.brand.audited_by_v1
					}
					className="pt-2"
				/>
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
					<ArrowLineDown className="size-4 text-primary sm:size-5" />
					<CardTitle className="text-base sm:text-lg">
						{fixedDepositAsset
							? `${translations.deposit.title} ${fixedDepositAsset}`
							: translations.deposit.title}
					</CardTitle>
				</div>
				<CardDescription className="text-sm">
					{translations.deposit.description}
				</CardDescription>
			</CardHeader>
			<CardContent className="space-y-3 sm:space-y-4">{body}</CardContent>
		</Card>
	);
}
