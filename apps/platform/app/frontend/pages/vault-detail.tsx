import { Head, Link, usePage } from "@inertiajs/react";
import {
	ArrowLeft,
	ArrowLineDown,
	ArrowLineUp,
	ArrowSquareOut,
	CaretDown,
	CaretUp,
	Copy,
	Info,
	PiggyBank,
	SpinnerGap,
	TrendUp,
} from "@phosphor-icons/react";
import * as Collapsible from "@radix-ui/react-collapsible";
import { useQueryClient } from "@tanstack/react-query";
import {
	type ReactNode,
	useCallback,
	useEffect,
	useMemo,
	useRef,
	useState,
} from "react";
import { toast } from "sonner";
import {
	allocationColor,
	Badge,
	Button,
	Eyebrow,
	Heading,
	StatCard,
	StatCardGroup,
	Table,
	TableBody,
	TableCell,
	TableHead,
	TableHeader,
	TableRow,
	Text,
	ToggleGroup,
	ToggleGroupItem,
	type TokenType,
	Tooltip,
	TooltipContent,
	TooltipProvider,
	TooltipTrigger,
} from "ui";
import { type Address, isAddress } from "viem";
import { useAccount, useChainId, useReadContracts } from "wagmi";
import { AuditBadge } from "@/components/audit-badge";
import {
	ConnectWalletOverlay,
	DepositCard,
	NetworkMismatchBanner,
	type TransactionCompletedDetails,
	WithdrawCard,
} from "@/components/deposit-withdraw";
import {
	type OptimisticTransaction,
	TransactionHistory,
} from "@/components/transaction-history";
import {
	type ContractInfo,
	type OnChainProvider,
	providerAllocationCurrentApy,
	providerAllocationDisplayLabel,
} from "@/hooks/use-portfolio-positions";
import Layout from "@/layouts/app-layout";
import { fireClaimConfetti } from "@/lib/confetti";
import { useExchangeRates } from "@/lib/exchange-rates";
import { getExplorerBaseUrl, getExplorerTxUrl } from "@/lib/explorer-urls";
import { EVENTS, trackEvent } from "@/lib/posthog";
import type {
	ErrorTranslations,
	SharedProps,
	VaultDetailTranslations,
} from "@/lib/types";
import { apiFetch, formatUsdCompact } from "@/lib/utils";
import {
	type ErnTokenAddresses,
	type ErnVaultAddresses,
	formatTokenAmount,
	parseFormattedNumber,
	TOKEN_DECIMALS,
	useAddresses,
	useNetworkCheck,
	useTransactionFlow,
} from "@/onchain";
import { VaultProvider } from "@/onchain/vault-context";
import {
	ernAbi,
	ernVaultV2Abi,
	providerAbi,
	useWriteErnClaimYield,
	useWriteErnVaultV2ClaimRewards,
} from "@/wagmi.generated";

interface AllocationSnapshot {
	allocations: Array<{
		provider: string;
		weight_bps: number;
		provider_label?: string | null;
	}>;
	effective_from: string;
	source: string;
}

interface LastHarvestInfo {
	block_timestamp: string | null;
	reward_bought: string;
	fee_taken: string;
	user_rewards: string;
}

interface VaultDetailProps {
	contract: ContractInfo & { allocation_history?: AllocationSnapshot[] };
	lastHarvest: LastHarvestInfo | null;
	nextHarvestAt: string;
	totalDistributed: string;
	yieldFeePercentage?: number;
	txHistoryPageSize?: number;
	translations: VaultDetailTranslations;
	[key: string]: unknown;
}

function formatWbtc(weiStr: string): string {
	const raw = (weiStr || "0").trim();
	const intPart = raw.includes(".") ? raw.slice(0, raw.indexOf(".")) : raw;
	const wei = BigInt(intPart === "" || intPart === "-" ? "0" : intPart);
	return formatTokenAmount(wei, TOKEN_DECIMALS.wBTC, 6);
}

const DAY_MS = 86_400_000;
const DEFAULT_LOCALE = "en";

function localizedPath(path: string, locale: string) {
	const normalizedPath = path === "" ? "/" : path;
	if (locale === DEFAULT_LOCALE) return normalizedPath;
	return normalizedPath === "/" ? `/${locale}` : `/${locale}${normalizedPath}`;
}

/** `from=vaults` → vaults list; anything else (including missing) → portfolio. */
function vaultDetailBackTargetFromUrl(url: string): "vaults" | "portfolio" {
	const [, rawQuery] = url.split("?");
	if (!rawQuery) return "portfolio";
	const from = new URLSearchParams(rawQuery).get("from");
	return from === "vaults" ? "vaults" : "portfolio";
}

function formatHarvestDateTime(iso: string): string {
	const d = new Date(iso);
	if (Number.isNaN(d.getTime())) return iso;
	return new Intl.DateTimeFormat(undefined, {
		dateStyle: "medium",
		timeStyle: "short",
	}).format(d);
}

/** Past-only relative label: minutes if &lt; 1h, hours if &lt; 1d, then days, weeks, months, years. */
function harvestRelativeAgo(iso: string, nowMs: number): string {
	const t = new Date(iso).getTime();
	const ms = nowMs - t;
	if (Number.isNaN(t)) return "\u2014";
	if (ms < 0) return formatHarvestDateTime(iso);

	const rtf = new Intl.RelativeTimeFormat(undefined, { numeric: "auto" });

	if (ms < 60_000) return rtf.format(0, "second");

	if (ms < 3_600_000) {
		return rtf.format(-Math.floor(ms / 60_000), "minute");
	}
	if (ms < DAY_MS) {
		return rtf.format(-Math.floor(ms / 3_600_000), "hour");
	}
	if (ms < 7 * DAY_MS) {
		return rtf.format(-Math.floor(ms / DAY_MS), "day");
	}
	if (ms < 30 * DAY_MS) {
		return rtf.format(-Math.floor(ms / (7 * DAY_MS)), "week");
	}
	if (ms < 365 * DAY_MS) {
		return rtf.format(-Math.max(1, Math.floor(ms / (30 * DAY_MS))), "month");
	}
	return rtf.format(-Math.max(1, Math.floor(ms / (365 * DAY_MS))), "year");
}

/** Matches admin harvests `formatTimeUntil` (countdown to scheduled next harvest). */
function formatTimeUntil(dateString: string, nowMs: number): string {
	const t = new Date(dateString).getTime();
	const diffMs = t - nowMs;
	if (Number.isNaN(t)) return "\u2014";
	if (diffMs <= 0) return "Now";

	const totalSecs = Math.floor(diffMs / 1_000);
	const diffHours = Math.floor(totalSecs / 3_600);
	const diffMins = Math.floor((totalSecs % 3_600) / 60);
	const diffSecs = totalSecs % 60;
	if (diffHours === 0) return `in ${diffMins}m ${diffSecs}s`;
	return `in ${diffHours}h ${diffMins}m ${diffSecs}s`;
}

type ApyPeriod = "7d" | "30d" | "90d";

const APY_PERIOD_KEYS: Record<ApyPeriod, keyof ContractInfo> = {
	"7d": "apy_7_days",
	"30d": "apy_30_days",
	"90d": "apy_90_days",
};

function VaultHeader({
	contract,
	chainName,
	translations,
}: {
	contract: ContractInfo;
	chainName: string;
	translations: VaultDetailTranslations;
}) {
	const [apyPeriod, setApyPeriod] = useState<ApyPeriod>("7d");

	const shortAddress = contract.address
		? `${contract.address.slice(0, 6)}\u2026${contract.address.slice(-4)}`
		: "";

	const selectedApy = contract[APY_PERIOD_KEYS[apyPeriod]] as number | null;

	return (
		<div className="flex flex-col gap-4 sm:flex-row sm:items-start sm:justify-between">
			{/* Left: identity */}
			<div className="space-y-2">
				<Heading as="h1" size="md" weight="medium">
					{contract.name}
				</Heading>
				<Text as="p" size="sm">
					{contract.underlying_asset} → {contract.counterparty_asset}
				</Text>
				<div className="flex flex-wrap items-center gap-2">
					<Badge variant="secondary">V{contract.version}</Badge>
					<Badge variant="secondary">{chainName}</Badge>
					{shortAddress && (
						<Text as="span" size="sm" className="font-mono tabular-nums">
							{shortAddress}
							<ArrowSquareOut className="ml-1 inline size-3" />
						</Text>
					)}
				</div>
			</div>

			{/* Right: metrics */}
			<div className="flex items-end gap-6">
				<div className="text-right">
					<div className="flex items-center justify-end gap-2">
						<Eyebrow>{translations.page.trailing_apy}</Eyebrow>
						<ToggleGroup
							value={[apyPeriod]}
							onValueChange={(v) => {
								if (v.length > 0) setApyPeriod(v[0] as ApyPeriod);
							}}
							size="xs"
						>
							{(["7d", "30d", "90d"] as const).map((p) => (
								<ToggleGroupItem key={p} value={p}>
									{translations.page.periods[p]}
								</ToggleGroupItem>
							))}
						</ToggleGroup>
					</div>
					<Heading
						as="p"
						size="sm"
						weight="medium"
						tone="primary"
						className="tabular-nums"
					>
						{selectedApy != null ? `${selectedApy.toFixed(2)}%` : "\u2014"}
					</Heading>
				</div>
				<div className="text-right">
					<Eyebrow>{translations.page.current_apy}</Eyebrow>
					<Heading
						as="p"
						size="sm"
						weight="medium"
						tone="primary"
						className="tabular-nums"
					>
						{contract.current_apy != null
							? `${contract.current_apy.toFixed(2)}%`
							: "\u2014"}
					</Heading>
				</div>
				<div className="text-right">
					<Eyebrow>TVL</Eyebrow>
					<Heading as="p" size="sm" weight="medium" className="tabular-nums">
						{formatUsdCompact(contract.total_assets_usd)}
					</Heading>
				</div>
			</div>
		</div>
	);
}

function defaultWithdrawAssetForVault(
	underlying: string,
): "USDC" | "USDT" | undefined {
	if (underlying === "USDC" || underlying === "USDT") return underlying;
	return undefined;
}

function VaultActionCard({
	translations,
	errorTranslations,
	vaultAddresses,
	tokenAddresses,
	underlyingAsset,
	pageVaultAddress,
	pageVaultVersion,
	pageUnderlyingTokenAddress,
	onTransactionComplete,
}: {
	translations: VaultDetailTranslations;
	errorTranslations: ErrorTranslations;
	vaultAddresses: ErnVaultAddresses;
	tokenAddresses: ErnTokenAddresses;
	underlyingAsset: string;
	pageVaultAddress: string;
	pageVaultVersion: number;
	pageUnderlyingTokenAddress?: string | null;
	onTransactionComplete?: (details: TransactionCompletedDetails) => void;
}) {
	const { isConnected } = useAccount();
	const {
		isWrongNetwork,
		expectedChainName,
		switchToCorrectNetwork,
		isSwitching,
	} = useNetworkCheck();
	const dw = translations.components.deposit_withdraw;
	const defaultWithdraw = defaultWithdrawAssetForVault(underlyingAsset);
	const scopedVaultAddress = isAddress(pageVaultAddress)
		? (pageVaultAddress as Address)
		: undefined;
	const scopedVaultVersion: 1 | 2 = pageVaultVersion === 2 ? 2 : 1;
	const scopedUnderlying =
		pageUnderlyingTokenAddress && isAddress(pageUnderlyingTokenAddress)
			? (pageUnderlyingTokenAddress as Address)
			: undefined;

	type ActionTab = "deposit" | "withdraw";
	const [activeTab, setActiveTab] = useState<ActionTab>("deposit");

	return (
		<div className="flex h-full flex-col rounded-2xl bg-card p-8 sm:p-10">
			<ToggleGroup
				value={[activeTab]}
				onValueChange={(value) => {
					if (value.length > 0) setActiveTab(value[0] as ActionTab);
				}}
				className="w-full"
			>
				<ToggleGroupItem value="deposit" className="flex-1">
					<ArrowLineDown className="size-4" />
					{translations.page.deposit}
				</ToggleGroupItem>
				<ToggleGroupItem value="withdraw" className="flex-1">
					<ArrowLineUp className="size-4" />
					{translations.page.withdraw}
				</ToggleGroupItem>
			</ToggleGroup>

			{isConnected && isWrongNetwork && (
				<div className="mt-4">
					<NetworkMismatchBanner
						expectedNetwork={expectedChainName}
						onSwitch={switchToCorrectNetwork}
						isSwitching={isSwitching}
						translations={{
							wrong_network: dw.transaction.wrong_network,
							wrong_network_description:
								dw.transaction.wrong_network_description,
							switch_network: dw.transaction.switch_network,
						}}
					/>
				</div>
			)}

			<div className="mt-8 flex flex-1 flex-col">
				<Text size="sm" className="mb-6 text-center text-muted-foreground">
					{activeTab === "deposit"
						? dw.deposit.description
						: dw.withdraw.description}
				</Text>

				{activeTab === "deposit" &&
					(!isConnected ? (
						<ConnectWalletOverlay
							prompt={dw.deposit.connect_prompt}
							buttonLabel={dw.connect_wallet}
						/>
					) : (
						<DepositCard
							variant="embedded"
							fixedDepositAsset={defaultWithdraw}
							pageVaultAddress={scopedVaultAddress}
							pageVaultVersion={scopedVaultVersion}
							pageUnderlyingTokenAddress={scopedUnderlying}
							translations={dw}
							errorTranslations={errorTranslations}
							vaultAddresses={vaultAddresses}
							tokenAddresses={tokenAddresses}
							onTransactionComplete={onTransactionComplete}
						/>
					))}

				{activeTab === "withdraw" &&
					(!isConnected ? (
						<ConnectWalletOverlay
							prompt={dw.withdraw.connect_prompt}
							buttonLabel={dw.connect_wallet}
						/>
					) : (
						<WithdrawCard
							variant="embedded"
							fixedWithdrawAsset={defaultWithdraw}
							pageVaultAddress={scopedVaultAddress}
							pageVaultVersion={scopedVaultVersion}
							translations={dw}
							errorTranslations={errorTranslations}
							vaultAddresses={vaultAddresses}
							onTransactionComplete={onTransactionComplete}
						/>
					))}
			</div>

			<div className="mt-8 flex justify-center">
				<AuditBadge
					label={
						scopedVaultVersion === 2
							? translations.brand.audited_by_v2
							: translations.brand.audited_by_v1
					}
				/>
			</div>
		</div>
	);
}

function useVaultPosition(contract: ContractInfo) {
	const { address: userAddress, isConnected } = useAccount();
	const isV1 = contract.version === 1;
	const abi = isV1 ? ernAbi : ernVaultV2Abi;
	const claimableFn = isV1 ? "claimableYield" : "earned";

	const { data, isLoading, refetch } = useReadContracts({
		contracts: [
			{
				address: contract.address as Address,
				abi,
				functionName: "balanceOf",
				args: userAddress ? [userAddress] : undefined,
			},
			{
				address: contract.address as Address,
				abi,
				functionName: claimableFn,
				args: userAddress ? [userAddress] : undefined,
			},
		],
		// biome-ignore lint/suspicious/noExplicitAny: wagmi typing
		query: { enabled: isConnected && !!userAddress, staleTime: 30_000 } as any,
	});

	const convertEnabled =
		!isV1 && isConnected && !!data?.[0] && data[0].status === "success";
	const shares =
		data?.[0]?.status === "success"
			? (data[0].result as unknown as bigint)
			: 0n;

	const firstReady = data?.[0]?.status === "success";

	const { data: convertData } = useReadContracts({
		contracts: [
			{
				address: contract.address as Address,
				abi: ernVaultV2Abi,
				functionName: "convertToAssets",
				args: [shares],
			},
		],
		query: { enabled: convertEnabled, staleTime: 30_000 },
	});

	const convertReady = convertData?.[0]?.status === "success";
	/** Underlying asset amount; null while RPC data is still settling (avoid showing share units as assets). */
	const balance: bigint | null = isV1
		? firstReady
			? shares
			: null
		: !firstReady
			? null
			: shares === 0n
				? 0n
				: convertReady
					? (convertData[0].result as unknown as bigint)
					: null;

	const claimable =
		data?.[1]?.status === "success"
			? (data[1].result as unknown as bigint)
			: 0n;

	const claimableReady = data?.[1]?.status === "success";

	return {
		balance,
		claimable,
		claimableReady,
		isLoading,
		refetch,
	};
}

function useVaultRewardState(contract: ContractInfo) {
	const isV2 = contract.version === 2;

	const { data, isLoading } = useReadContracts({
		contracts: [
			{
				address: contract.address as Address,
				abi: ernVaultV2Abi,
				functionName: "rewardRate",
			},
			{
				address: contract.address as Address,
				abi: ernVaultV2Abi,
				functionName: "rewardDuration",
			},
			{
				address: contract.address as Address,
				abi: ernVaultV2Abi,
				functionName: "totalAssets",
			},
		],
		query: { enabled: isV2, staleTime: 60_000 },
	});

	const rewardRate =
		data?.[0]?.status === "success"
			? (data[0].result as unknown as bigint)
			: 0n;
	const rewardDuration =
		data?.[1]?.status === "success"
			? Number(data[1].result as unknown as bigint)
			: 0;
	const totalAssets =
		data?.[2]?.status === "success"
			? (data[2].result as unknown as bigint)
			: 0n;

	return { rewardRate, rewardDuration, totalAssets, isLoading };
}

function useOnChainProviders(contract: ContractInfo) {
	const isV2 = contract.version === 2;

	const { data: providersData } = useReadContracts({
		contracts: [
			{
				address: contract.address as Address,
				abi: ernVaultV2Abi,
				functionName: "getProviders",
			},
			{
				address: contract.address as Address,
				abi: ernVaultV2Abi,
				functionName: "allocationMargin",
			},
		],
		query: { enabled: isV2, staleTime: 5 * 60_000 },
	});

	const providerAddresses: Address[] =
		providersData?.[0]?.status === "success" &&
		Array.isArray(providersData[0].result)
			? (providersData[0].result as Address[])
			: [];

	const marginBps =
		providersData?.[1]?.status === "success"
			? Number(providersData[1].result as unknown as bigint)
			: 0;

	// biome-ignore lint/suspicious/noExplicitAny: wagmi typing
	const detailCalls: any[] = [];
	for (const addr of providerAddresses) {
		detailCalls.push(
			{ address: addr, abi: providerAbi, functionName: "name" },
			{ address: addr, abi: providerAbi, functionName: "totalAssets" },
			{
				address: contract.address as Address,
				abi: ernVaultV2Abi,
				functionName: "targetAllocation",
				args: [addr],
			},
		);
	}

	const { data: detailData } = useReadContracts({
		contracts: detailCalls,
		query: { enabled: isV2 && providerAddresses.length > 0, staleTime: 60_000 },
	});

	const providers = useMemo(() => {
		if (!detailData || providerAddresses.length === 0) return [];
		const result: Array<
			OnChainProvider & { totalAssets: bigint; targetBps: number }
		> = [];
		for (let i = 0; i < providerAddresses.length; i++) {
			const nameRes = detailData[i * 3];
			const assetsRes = detailData[i * 3 + 1];
			const targetRes = detailData[i * 3 + 2];
			result.push({
				address: providerAddresses[i],
				name:
					nameRes?.status === "success"
						? (nameRes.result as string)
						: providerAddresses[i],
				weight_bps:
					targetRes?.status === "success"
						? Number(targetRes.result as unknown as bigint)
						: 0,
				totalAssets:
					assetsRes?.status === "success"
						? (assetsRes.result as unknown as bigint)
						: 0n,
				targetBps:
					targetRes?.status === "success"
						? Number(targetRes.result as unknown as bigint)
						: 0,
			});
		}
		return result;
	}, [detailData, providerAddresses]);

	return { providers, marginBps };
}

type EarnedPeriod = "7d" | "30d" | "all";

function PositionSection({
	contract,
	translations,
	onClaimComplete,
}: {
	contract: ContractInfo;
	translations: VaultDetailTranslations;
	onClaimComplete?: (details: TransactionCompletedDetails) => void;
}) {
	const { isConnected, address } = useAccount();
	const chainId = useChainId();
	const queryClient = useQueryClient();
	const { isWrongNetwork } = useNetworkCheck();
	const claimFlow = useTransactionFlow();
	const { writeContractAsync: writeClaimV1 } = useWriteErnClaimYield();
	const { writeContractAsync: writeClaimV2 } = useWriteErnVaultV2ClaimRewards();
	const {
		balance,
		claimable,
		claimableReady,
		refetch: refetchPosition,
	} = useVaultPosition(contract);
	const { toUsd } = useExchangeRates();
	const claimAmountAtStartRef = useRef<string | null>(null);
	const lastHandledClaimSuccessHashRef = useRef<string | null>(null);
	const dwTx = translations.components.deposit_withdraw.transaction;
	const errorTranslations = translations.errors;

	const [earnedPeriod, setEarnedPeriod] = useState<EarnedPeriod>("all");
	const [periodEarnings, setPeriodEarnings] = useState<{
		wbtc: number;
		usd: number;
	} | null>(null);
	const [isPeriodLoading, setIsPeriodLoading] = useState(false);
	const [optimisticEarnedWbtc, setOptimisticEarnedWbtc] = useState(0);
	const fetchControllerRef = useRef<AbortController | null>(null);
	/** Backend `total_wbtc_earned` snapshot when optimistic overlay started (first claim before indexer). */
	const backendSnapshotForPendingRef = useRef(0);
	const backendWbtcRef = useRef(0);

	const fetchPeriodEarnings = useCallback(
		async (selectedPeriod: EarnedPeriod) => {
			fetchControllerRef.current?.abort();

			const controller = new AbortController();
			fetchControllerRef.current = controller;

			const params = new URLSearchParams();
			params.set("contract_address", contract.address);
			if (selectedPeriod !== "all") {
				params.set("period", selectedPeriod);
			}

			setIsPeriodLoading(true);
			try {
				const response = await apiFetch(`/api/earnings?${params}`, {
					signal: controller.signal,
				});
				if (controller.signal.aborted) return;
				if (response.ok) {
					const data = await response.json();
					setPeriodEarnings({
						wbtc: data.total_wbtc_earned,
						usd: data.usd_value,
					});
				} else {
					setPeriodEarnings(null);
				}
			} catch (error) {
				if (error instanceof DOMException && error.name === "AbortError")
					return;
				throw error;
			} finally {
				if (!controller.signal.aborted) {
					setIsPeriodLoading(false);
				}
			}
		},
		[contract.address],
	);

	const handlePeriodChange = useCallback((period: EarnedPeriod) => {
		setEarnedPeriod(period);
	}, []);

	useEffect(() => {
		fetchControllerRef.current?.abort();
		setPeriodEarnings(null);
		if (!isConnected) {
			setIsPeriodLoading(false);
			return;
		}
		// Re-fetch when `address` changes (API uses wallet session tied to connected account).
		void address;
		fetchPeriodEarnings(earnedPeriod);
	}, [isConnected, address, earnedPeriod, fetchPeriodEarnings]);

	useEffect(() => {
		if (!isConnected) {
			setOptimisticEarnedWbtc(0);
			backendSnapshotForPendingRef.current = 0;
		}
	}, [isConnected]);

	// biome-ignore lint/correctness/useExhaustiveDependencies: reset pending earned when vault or period scope changes
	useEffect(() => {
		setOptimisticEarnedWbtc(0);
		backendSnapshotForPendingRef.current = 0;
	}, [contract.address, earnedPeriod]);

	const balanceFormatted =
		balance == null ? "\u2014" : formatTokenAmount(balance, contract.decimals);
	const claimableFormatted = formatTokenAmount(
		claimable,
		TOKEN_DECIMALS.wBTC,
		8,
	);
	const claimableNum = parseFormattedNumber(claimableFormatted);
	const claimableUsd = toUsd(claimableNum, "wBTC");

	const backendWbtc = periodEarnings?.wbtc ?? 0;
	const backendUsd = periodEarnings?.usd ?? 0;
	backendWbtcRef.current = backendWbtc;

	useEffect(() => {
		if (optimisticEarnedWbtc <= 0) return;
		const pending = optimisticEarnedWbtc;
		const snap = backendSnapshotForPendingRef.current;
		if (backendWbtc >= snap + pending - 1e-10) {
			setOptimisticEarnedWbtc(0);
			backendSnapshotForPendingRef.current = 0;
		}
	}, [backendWbtc, optimisticEarnedWbtc]);

	// V1: backend harvest snapshots already include unclaimed rewards, so don't add on-chain claimable.
	// V2: backend only has realized claims, so add on-chain claimable for the unrealized portion.
	// Only include claimable in the lifetime ("all") view; 7d/30d use scoped backend values only.
	const isV1 = contract.version === 1;
	const includeClaimable = !isV1 && earnedPeriod === "all";
	const earnedClaimable = includeClaimable ? claimableNum : 0;
	const earnedClaimableUsd = includeClaimable ? claimableUsd : 0;
	const totalEarnedWbtc =
		backendWbtc + earnedClaimable + (isV1 ? 0 : optimisticEarnedWbtc);
	const earnedFormatted = totalEarnedWbtc.toFixed(8);
	const earnedUsd =
		backendUsd +
		earnedClaimableUsd +
		(isV1 ? 0 : toUsd(optimisticEarnedWbtc, "wBTC"));

	const handleClaimAll = useCallback(async () => {
		if (
			!address ||
			!claimableReady ||
			claimable === 0n ||
			isWrongNetwork ||
			!isAddress(contract.address)
		) {
			return;
		}
		const vaultAddr = contract.address as Address;
		claimAmountAtStartRef.current = claimableFormatted;
		trackEvent(EVENTS.WITHDRAW_INITIATED, {
			asset: "wBTC",
			amount: claimableFormatted,
			type: "yield_claim",
			context: "vault_detail",
		});
		await claimFlow.execute({}, async () => {
			if (contract.version === 1) {
				return writeClaimV1({ address: vaultAddr });
			}
			return writeClaimV2({ address: vaultAddr });
		});
	}, [
		address,
		claimFlow,
		claimable,
		claimableFormatted,
		claimableReady,
		contract.address,
		contract.version,
		isWrongNetwork,
		writeClaimV1,
		writeClaimV2,
	]);

	// biome-ignore lint/correctness/useExhaustiveDependencies: fire-once on tx completion
	useEffect(() => {
		if (claimFlow.state.status !== "success" || !claimFlow.hash) return;
		if (lastHandledClaimSuccessHashRef.current === claimFlow.hash) return;
		lastHandledClaimSuccessHashRef.current = claimFlow.hash;
		const amountStr = claimAmountAtStartRef.current ?? claimableFormatted;
		claimAmountAtStartRef.current = null;
		const explorerUrl = getExplorerTxUrl(claimFlow.hash, chainId);
		trackEvent(EVENTS.YIELD_CLAIMED, {
			asset: "wBTC",
			amount: amountStr,
			tx_hash: claimFlow.hash,
			context: "vault_detail",
		});
		toast.success(
			dwTx.toast.claim_success.replace("%{amount}", amountStr),
			explorerUrl
				? {
						action: {
							label: dwTx.toast.view_on_explorer,
							onClick: () => window.open(explorerUrl, "_blank"),
						},
					}
				: undefined,
		);
		fireClaimConfetti();
		void refetchPosition();
		void fetchPeriodEarnings(earnedPeriod);
		void queryClient.invalidateQueries({ queryKey: ["readContract"] });
		void queryClient.invalidateQueries({ queryKey: ["readContracts"] });
		const claimedNum = parseFormattedNumber(amountStr);
		if (contract.version !== 1) {
			setOptimisticEarnedWbtc((prev) => {
				if (prev === 0) {
					backendSnapshotForPendingRef.current = backendWbtcRef.current;
				}
				return prev + claimedNum;
			});
		}
		onClaimComplete?.({
			type: "yield_claimed",
			amount: claimedNum,
			asset: "wBTC",
			txHash: claimFlow.hash,
		});
	}, [claimFlow.state.status, claimFlow.hash]);

	// biome-ignore lint/correctness/useExhaustiveDependencies: fire-once on tx error
	useEffect(() => {
		if (!claimFlow.isError || !claimFlow.errorKey) return;
		if (claimFlow.errorKey !== "user_rejected") {
			trackEvent(EVENTS.WITHDRAW_FAILED, {
				asset: "wBTC",
				amount: claimAmountAtStartRef.current ?? claimableFormatted,
				error: claimFlow.errorKey,
				type: "yield_claim",
				context: "vault_detail",
			});
		}
		const errorMessage =
			errorTranslations[claimFlow.errorKey as keyof ErrorTranslations];
		if (errorMessage && claimFlow.errorKey !== "user_rejected") {
			toast.error(dwTx.toast.transaction_failed, {
				description: errorMessage,
			});
		}
		claimAmountAtStartRef.current = null;
	}, [claimFlow.isError, claimFlow.errorKey]);

	const tokenType = contract.underlying_asset.toLowerCase() as TokenType;

	if (!isConnected) {
		return (
			<section>
				<StatCardGroup>
					<p className="text-sm text-muted-foreground sm:col-span-3">
						{translations.page.connect_prompt}
					</p>
				</StatCardGroup>
			</section>
		);
	}

	return (
		<section>
			<TooltipProvider delay={0} closeDelay={0}>
				<StatCardGroup columns={2}>
					<StatCard
						label={translations.page.deposited}
						token={tokenType}
						value={balanceFormatted}
						unit={contract.underlying_asset}
						loading={balance == null}
						className="sm:col-span-2"
					/>

					<StatCard
						label={translations.page.claimable}
						icon={PiggyBank}
						tone="primary"
						tooltip={translations.page.claimable_tooltip}
						value={claimableFormatted}
						unit="wBTC"
						secondary={`≈ $${claimableUsd.toFixed(2)}`}
						loading={!claimableReady}
						footer={
							claimableReady && claimable > 0n ? (
								<Button
									variant="solid"
									colorScheme="primary"
									size="sm"
									onClick={() => void handleClaimAll()}
									disabled={
										claimFlow.isPending ||
										isWrongNetwork ||
										!isAddress(contract.address)
									}
									title={
										isWrongNetwork ? dwTx.wrong_network_description : undefined
									}
								>
									{claimFlow.isPending ? (
										<SpinnerGap className="size-4 animate-spin" aria-hidden />
									) : null}
									{claimFlow.isPending
										? dwTx.processing
										: translations.page.claim}
								</Button>
							) : undefined
						}
					/>

					<StatCard
						label={translations.page.earned}
						icon={TrendUp}
						tone="success"
						tooltip={translations.page.earned_tooltip}
						value={earnedFormatted}
						unit="wBTC"
						secondary={`≈ $${earnedUsd.toFixed(2)}`}
						loading={isPeriodLoading}
						footer={
							<ToggleGroup
								value={[earnedPeriod]}
								onValueChange={(v) => {
									if (v.length > 0) handlePeriodChange(v[0] as EarnedPeriod);
								}}
								size="xs"
							>
								{(
									Object.entries(translations.page.earned_periods) as [
										EarnedPeriod,
										string,
									][]
								).map(([value, label]) => (
									<ToggleGroupItem key={value} value={value}>
										{label}
									</ToggleGroupItem>
								))}
							</ToggleGroup>
						}
					/>
				</StatCardGroup>
			</TooltipProvider>
		</section>
	);
}

function RewardsSection({
	contract,
	lastHarvest,
	nextHarvestAt,
	totalDistributed,
	translations,
}: {
	contract: ContractInfo;
	lastHarvest: LastHarvestInfo | null;
	nextHarvestAt: string;
	totalDistributed: string;
	translations: VaultDetailTranslations;
}) {
	const { isConnected } = useAccount();
	const { rewardRate, totalAssets } = useVaultRewardState(contract);
	const { balance } = useVaultPosition(contract);

	const [harvestNowMs, setHarvestNowMs] = useState(() => Date.now());
	useEffect(() => {
		if (!lastHarvest?.block_timestamp && !nextHarvestAt) return;
		const id = window.setInterval(() => setHarvestNowMs(Date.now()), 1_000);
		return () => clearInterval(id);
	}, [lastHarvest?.block_timestamp, nextHarvestAt]);

	// On-chain rewardRate is wBTC per second scaled by REWARD_RATE_PRECISION (1e18); see RewardStreaming.sol.
	const REWARD_RATE_PRECISION = 10n ** 18n;
	const dailyWbtcSmallest =
		rewardRate > 0n ? (rewardRate * 86400n) / REWARD_RATE_PRECISION : 0n;
	const dailyRateWbtc = Number(dailyWbtcSmallest) / 10 ** TOKEN_DECIMALS.wBTC;

	const userPortion =
		totalAssets > 0n && balance != null && balance > 0n
			? (Number(balance) / Number(totalAssets)) * 100
			: 0;

	const userDailyRate = dailyRateWbtc * (userPortion / 100);

	const lastHarvestAgo = lastHarvest?.block_timestamp
		? harvestRelativeAgo(lastHarvest.block_timestamp, harvestNowMs)
		: "\u2014";
	const lastHarvestExact = lastHarvest?.block_timestamp
		? formatHarvestDateTime(lastHarvest.block_timestamp)
		: null;

	const nextHarvestLabel = nextHarvestAt
		? formatTimeUntil(nextHarvestAt, harvestNowMs)
		: "\u2014";
	const nextHarvestExact = nextHarvestAt
		? formatHarvestDateTime(nextHarvestAt)
		: null;

	return (
		<section>
			<div className="mb-4 flex items-baseline justify-between gap-4">
				<Eyebrow as="h2">{translations.page.rewards.title}</Eyebrow>
				{contract.version === 2 &&
					isConnected &&
					balance != null &&
					balance > 0n && (
						<div className="flex gap-4">
							<Eyebrow as="span">
								{translations.page.rewards.your_portion}{" "}
								<span className="font-semibold tabular-nums text-foreground">
									{userPortion.toFixed(3)}%
								</span>
							</Eyebrow>
							<Eyebrow as="span">
								{translations.page.rewards.daily_rate}{" "}
								<span className="font-semibold tabular-nums text-foreground">
									{userDailyRate.toFixed(8)} wBTC
								</span>
							</Eyebrow>
						</div>
					)}
			</div>
			<TooltipProvider delay={0} closeDelay={0}>
				<StatCardGroup columns={2}>
					{contract.version === 2 && (
						<StatCard
							label={translations.page.rewards.distribution_rate}
							tone="primary"
							tooltip={translations.page.rewards.distribution_rate_tooltip}
							value={dailyRateWbtc.toFixed(6)}
							unit={`wBTC ${translations.page.rewards.per_day}`}
						/>
					)}
					<StatCard
						label={translations.page.rewards.total_distributed}
						value={formatWbtc(totalDistributed)}
						unit="wBTC"
					/>
					<StatCard
						label={translations.page.rewards.last_harvest}
						value={lastHarvestAgo}
						secondary={lastHarvestExact ?? undefined}
					/>
					<StatCard
						label={translations.page.rewards.next_harvest_est}
						tooltip={translations.page.rewards.next_harvest_est_tooltip}
						value={nextHarvestLabel}
						secondary={nextHarvestExact ?? undefined}
					/>
				</StatCardGroup>
			</TooltipProvider>
		</section>
	);
}

function ProviderAllocationTable({
	contract,
	translations,
}: {
	contract: ContractInfo;
	translations: VaultDetailTranslations;
}) {
	const { providers, marginBps } = useOnChainProviders(contract);
	const isV2 = contract.version === 2;

	const allocations = isV2
		? providers.map((p) => ({
				...p,
				rowApy: providerAllocationCurrentApy(
					contract.provider_allocations,
					p.name,
				),
			}))
		: contract.provider_allocations
				.filter((p) => p.weight_bps > 0)
				.map((p) => ({
					...p,
					name: providerAllocationDisplayLabel(p),
					address: "",
					totalAssets: 0n,
					targetBps: p.weight_bps,
					rowApy: p.current_apy ?? null,
				}));

	const totalProviderAssets = allocations.reduce(
		(sum, p) => sum + (p.totalAssets ?? 0n),
		0n,
	);

	return (
		<section>
			<Eyebrow as="h2" className="mb-4">
				{translations.page.vault_info.title}
			</Eyebrow>

			<TooltipProvider delay={0} closeDelay={0}>
				<div className="rounded-xl bg-card">
					<div className="flex items-center justify-between px-5 pb-0 pt-5 sm:px-6 sm:pt-6">
						<div className="flex items-center gap-3">
							<Heading as="h3" size="sm" weight="medium">
								{translations.page.vault_info.provider_allocation}
							</Heading>
							{isV2 && marginBps > 0 && (
								<Badge variant="secondary">
									{translations.page.vault_info.max_drift}{" "}
									{(marginBps / 100).toFixed(1)}%
								</Badge>
							)}
						</div>
						<Text size="sm">{translations.page.vault_info.managed_by}</Text>
					</div>

					<div className="p-5 sm:p-6">
						{/* Allocation bar */}
						<div className="mb-6 flex h-3 w-full overflow-hidden rounded-full bg-foreground/5">
							{allocations.map((p, i) => {
								const color = allocationColor(p.name, i);
								return (
									<div
										key={p.address || i}
										className={`flex-none transition-[width] ${"className" in color ? color.className : ""}`}
										style={{
											width: `${p.targetBps / 100}%`,
											...("style" in color && {
												backgroundColor: color.style,
											}),
										}}
									/>
								);
							})}
						</div>

						{/* Provider table */}
						<Table>
							<TableHeader>
								<TableRow>
									<TableHead>{translations.page.vault_info.provider}</TableHead>
									{isV2 && (
										<TableHead className="text-right">
											{translations.page.vault_info.capital}
										</TableHead>
									)}
									{isV2 && (
										<TableHead className="text-right">
											{translations.page.vault_info.current}
										</TableHead>
									)}
									<TableHead className="text-right">
										{translations.page.vault_info.target}
									</TableHead>
									{isV2 && (
										<TableHead className="text-right">
											<div className="flex items-center justify-end gap-1">
												{translations.page.vault_info.drift}
												<Tooltip>
													<TooltipTrigger>
														<Info className="size-3.5 cursor-help text-muted-foreground/60" />
													</TooltipTrigger>
													<TooltipContent>
														<p className="text-xs">
															{translations.page.vault_info.drift_tooltip}
														</p>
													</TooltipContent>
												</Tooltip>
											</div>
										</TableHead>
									)}
									<TableHead className="text-right">
										{translations.page.vault_info.apy}
									</TableHead>
								</TableRow>
							</TableHeader>
							<TableBody>
								{allocations.map((p, i) => {
									const hasFunds = totalProviderAssets > 0n;
									const currentPct = hasFunds
										? (Number(p.totalAssets ?? 0n) /
												Number(totalProviderAssets)) *
											100
										: 0;
									const targetPct = p.targetBps / 100;
									const driftPct = hasFunds ? currentPct - targetPct : 0;
									const capital =
										Number(p.totalAssets ?? 0n) / 10 ** contract.decimals;
									const color = allocationColor(p.name, i);

									return (
										<TableRow key={p.address || i}>
											<TableCell>
												<div className="flex items-center gap-2">
													<span
														className={`size-2 rounded-full ${"className" in color ? color.className : ""}`}
														style={
															"style" in color
																? { backgroundColor: color.style }
																: undefined
														}
													/>
													<span className="font-medium">{p.name}</span>
												</div>
											</TableCell>
											{isV2 && (
												<TableCell className="text-right tabular-nums">
													{formatUsdCompact(capital)}
												</TableCell>
											)}
											{isV2 && (
												<TableCell className="text-right tabular-nums">
													{currentPct.toFixed(1)}%
												</TableCell>
											)}
											<TableCell className="text-right tabular-nums">
												{targetPct.toFixed(1)}%
											</TableCell>
											{isV2 && (
												<TableCell
													className={`text-right tabular-nums font-medium ${
														driftPct < 0
															? "text-destructive"
															: driftPct > 0
																? "text-success"
																: "text-muted-foreground"
													}`}
												>
													{driftPct > 0 ? "+" : ""}
													{driftPct.toFixed(1)}%
												</TableCell>
											)}
											<TableCell className="text-right font-semibold tabular-nums">
												{p.rowApy != null
													? `${p.rowApy.toFixed(2)}%`
													: "\u2014"}
											</TableCell>
										</TableRow>
									);
								})}
							</TableBody>
						</Table>
					</div>
				</div>
			</TooltipProvider>
		</section>
	);
}

function formatDurationSeconds(sec: number): string {
	if (!Number.isFinite(sec) || sec < 0) return "\u2014";
	const days = sec / 86_400;
	const human =
		sec > 0 && sec % 86_400 === 0
			? ` (${days}d)`
			: sec >= 3_600 && sec % 3_600 === 0 && sec < 172_800
				? ` (${sec / 3_600}h)`
				: "";
	return `${sec}s${human}`;
}

function formatBpsWithPercent(bps: number): string {
	const pct = bps / 100;
	const pctStr = Number.isInteger(pct) ? `${pct}%` : `${pct.toFixed(1)}%`;
	return `${bps} bps (${pctStr})`;
}

function ExplorerAddressValue({
	address,
	chainId,
}: {
	address: Address;
	chainId: number;
}) {
	const short = `${address.slice(0, 6)}\u2026${address.slice(-4)}`;
	// Local Anvil (31337): use mainnet Etherscan URLs for manual testing (addresses won’t resolve).
	const explorerRoot =
		chainId === 31337 ? getExplorerBaseUrl(1) : getExplorerBaseUrl(chainId);
	const href = `${explorerRoot}/address/${address}`;
	const linkClass =
		"rounded p-1 text-muted-foreground transition-colors hover:bg-muted hover:text-foreground";

	return (
		<div className="flex flex-wrap items-center justify-end gap-2">
			<a
				href={href}
				target="_blank"
				rel="noopener noreferrer"
				className="font-mono text-sm tabular-nums text-foreground underline-offset-2 hover:underline"
			>
				{short}
			</a>
			<Button
				variant="ghost"
				size="icon-sm"
				aria-label="Copy address"
				onClick={() => void navigator.clipboard.writeText(address)}
			>
				<Copy className="size-3.5" />
			</Button>
			<a
				href={href}
				target="_blank"
				rel="noopener noreferrer"
				className={linkClass}
				aria-label="Open address on block explorer"
			>
				<ArrowSquareOut className="size-3.5" />
			</a>
		</div>
	);
}

function VaultDetailRow({
	fnLabel,
	description,
	children,
}: {
	fnLabel: string;
	description: string;
	children: ReactNode;
}) {
	return (
		<div className="flex flex-col gap-2 py-4 first:pt-0 last:pb-0 sm:flex-row sm:items-center sm:justify-between sm:gap-6">
			<div className="min-w-0 space-y-1">
				<Text as="span" size="sm" className="font-mono text-primary">
					{fnLabel}
				</Text>
				<Text as="p" size="sm">
					{description}
				</Text>
			</div>
			<div className="shrink-0 text-right sm:max-w-[min(100%,24rem)]">
				{children}
			</div>
		</div>
	);
}

function VaultDetailSubsection({
	title,
	children,
}: {
	title: string;
	children: ReactNode;
}) {
	return (
		<div className="space-y-0">
			<Eyebrow as="h3" className="mb-2">
				{title}
			</Eyebrow>
			<div className="rounded-lg bg-muted/20 px-4 sm:px-5">{children}</div>
		</div>
	);
}

function useVaultOnChainDetails(contract: ContractInfo, load: boolean) {
	const isV2 = contract.version === 2;
	const vault = contract.address;
	const vaultAddr = isAddress(vault) ? (vault as Address) : undefined;
	const enabled = load && isV2 && !!vaultAddr;

	const baseReads = useReadContracts({
		contracts: vaultAddr
			? [
					{
						address: vaultAddr,
						abi: ernVaultV2Abi,
						functionName: "asset",
					},
					{
						address: vaultAddr,
						abi: ernVaultV2Abi,
						functionName: "rewardToken",
					},
					{
						address: vaultAddr,
						abi: ernVaultV2Abi,
						functionName: "getApprovedRouters",
					},
					{
						address: vaultAddr,
						abi: ernVaultV2Abi,
						functionName: "rewardPerToken",
					},
					{
						address: vaultAddr,
						abi: ernVaultV2Abi,
						functionName: "rewardDuration",
					},
					{
						address: vaultAddr,
						abi: ernVaultV2Abi,
						functionName: "getProviders",
					},
					{
						address: vaultAddr,
						abi: ernVaultV2Abi,
						functionName: "protocolFeeBps",
					},
					{
						address: vaultAddr,
						abi: ernVaultV2Abi,
						functionName: "feeRecipient",
					},
					{
						address: vaultAddr,
						abi: ernVaultV2Abi,
						functionName: "maxAllocationPerProvider",
					},
					{
						address: vaultAddr,
						abi: ernVaultV2Abi,
						functionName: "rebalanceCooldown",
					},
					{
						address: vaultAddr,
						abi: ernVaultV2Abi,
						functionName: "allocationMargin",
					},
					{
						address: vaultAddr,
						abi: ernVaultV2Abi,
						functionName: "governanceTimelock",
					},
				]
			: [],
		// biome-ignore lint/suspicious/noExplicitAny: wagmi batch query typing
		query: { enabled, staleTime: 120_000 } as any,
	});

	const providerAddresses: Address[] = useMemo(() => {
		const r = baseReads.data?.[5];
		if (r?.status !== "success" || !Array.isArray(r.result)) return [];
		return r.result as Address[];
	}, [baseReads.data]);

	const nameContracts = useMemo(
		() =>
			providerAddresses.map((addr) => ({
				address: addr,
				abi: providerAbi,
				functionName: "name" as const,
			})),
		[providerAddresses],
	);

	const nameReads = useReadContracts({
		contracts: nameContracts,
		query: {
			enabled: enabled && providerAddresses.length > 0,
			staleTime: 120_000,
		},
	});

	return { baseReads, nameReads, providerAddresses, enabled };
}

function VaultOnChainDetailsSection({ contract }: { contract: ContractInfo }) {
	const [open, setOpen] = useState(false);
	const chainId = useChainId();
	const load = open;
	const { baseReads, nameReads, providerAddresses, enabled } =
		useVaultOnChainDetails(contract, load);

	const pickAddr = (i: number): Address | null => {
		const r = baseReads.data?.[i];
		if (r?.status !== "success" || typeof r.result !== "string") return null;
		return isAddress(r.result) ? (r.result as Address) : null;
	};

	const pickRouters = (i: number): Address[] => {
		const r = baseReads.data?.[i];
		if (r?.status !== "success" || !Array.isArray(r.result)) return [];
		return (r.result as Address[]).filter((a) => isAddress(a)) as Address[];
	};

	const pickUint = (i: number): bigint | null => {
		const r = baseReads.data?.[i];
		if (r?.status !== "success") return null;
		if (typeof r.result === "bigint") return r.result;
		if (typeof r.result === "number") return BigInt(r.result);
		return null;
	};

	const pickUint16 = (i: number): number | null => {
		const r = baseReads.data?.[i];
		if (r?.status !== "success") return null;
		if (typeof r.result === "bigint") return Number(r.result);
		if (typeof r.result === "number") return r.result;
		return null;
	};

	const asset = pickAddr(0);
	const rewardToken = pickAddr(1);
	const routers = pickRouters(2);
	const rewardPerToken = pickUint(3);
	const rewardDurationSec = pickUint(4);
	const protocolFeeBps = pickUint16(6);
	const feeRecipient = pickAddr(7);
	const maxAllocBps = pickUint16(8);
	const rebalanceCooldownSec = pickUint(9);
	const allocationMarginBps = pickUint16(10);
	const governanceTimelock = pickAddr(11);

	const providerLabels = useMemo(() => {
		if (contract.version !== 2) return [];
		if (!nameReads.data || providerAddresses.length === 0) return [];
		return providerAddresses.map((addr, i) => {
			const nr = nameReads.data?.[i];
			const name =
				nr?.status === "success" && typeof nr.result === "string"
					? nr.result
					: null;
			return { address: addr, name: name ?? addr };
		});
	}, [contract.version, nameReads.data, providerAddresses]);

	if (contract.version !== 2) return null;

	const isLoading =
		enabled &&
		(baseReads.isLoading ||
			(providerAddresses.length > 0 && nameReads.isLoading));

	const isError = baseReads.isError;

	return (
		<section>
			<Collapsible.Root open={open} onOpenChange={setOpen}>
				<div className="overflow-hidden rounded-xl bg-card">
					<Collapsible.Trigger className="flex w-full items-start justify-between gap-4 px-5 py-4 text-left transition-colors hover:bg-card-hover hover:shadow-card-hover sm:px-6">
						<div>
							<Heading as="h2" size="sm" weight="medium">
								Vault Details
							</Heading>
							<Text size="sm">On-chain contract state and parameters</Text>
						</div>
						{open ? (
							<CaretUp
								className="mt-0.5 size-5 shrink-0 text-muted-foreground"
								aria-hidden
							/>
						) : (
							<CaretDown
								className="mt-0.5 size-5 shrink-0 text-muted-foreground"
								aria-hidden
							/>
						)}
					</Collapsible.Trigger>
					<Collapsible.Content>
						<div className="space-y-6 px-5 py-5 sm:px-6">
							{isError ? (
								<Text size="sm" className="text-destructive">
									Could not load on-chain vault data.
								</Text>
							) : isLoading ? (
								<Text size="sm">{"Loading\u2026"}</Text>
							) : (
								<div className="space-y-6">
									<VaultDetailSubsection title="ERC-4626 base">
										<VaultDetailRow
											fnLabel="asset"
											description="Underlying deposit token."
										>
											{asset ? (
												<ExplorerAddressValue
													address={asset}
													chainId={chainId}
												/>
											) : (
												<span className="text-sm text-muted-foreground">
													{"\u2014"}
												</span>
											)}
										</VaultDetailRow>
										<VaultDetailRow
											fnLabel="rewardToken"
											description="Reward token distributed to depositors."
										>
											{rewardToken ? (
												<ExplorerAddressValue
													address={rewardToken}
													chainId={chainId}
												/>
											) : (
												<span className="text-sm text-muted-foreground">
													{"\u2014"}
												</span>
											)}
										</VaultDetailRow>
										<VaultDetailRow
											fnLabel="getApprovedRouters"
											description="Whitelisted routers used to swap yield into rewards."
										>
											{routers.length === 0 ? (
												<span className="text-sm text-muted-foreground">
													{"\u2014"}
												</span>
											) : (
												<ul className="space-y-2 text-right">
													{routers.map((r) => (
														<li key={r}>
															<ExplorerAddressValue
																address={r}
																chainId={chainId}
															/>
														</li>
													))}
												</ul>
											)}
										</VaultDetailRow>
									</VaultDetailSubsection>

									<VaultDetailSubsection title="Reward streaming">
										<VaultDetailRow
											fnLabel="rewardPerToken"
											description="Accumulated reward index (scaled by ACC_REWARD_PRECISION on-chain)."
										>
											<div className="flex flex-wrap items-center justify-end gap-2">
												<span className="break-all font-mono text-sm tabular-nums">
													{rewardPerToken != null
														? rewardPerToken.toLocaleString("en-US")
														: "\u2014"}
												</span>
												{rewardPerToken != null ? (
													<Button
														variant="ghost"
														size="icon-sm"
														aria-label="Copy value"
														onClick={() =>
															void navigator.clipboard.writeText(
																rewardPerToken.toString(),
															)
														}
													>
														<Copy className="size-3.5" />
													</Button>
												) : null}
											</div>
										</VaultDetailRow>
										<VaultDetailRow
											fnLabel="rewardDuration"
											description="Streaming window for each harvest."
										>
											<span className="font-mono text-sm tabular-nums">
												{rewardDurationSec != null
													? formatDurationSeconds(Number(rewardDurationSec))
													: "\u2014"}
											</span>
										</VaultDetailRow>
									</VaultDetailSubsection>

									<VaultDetailSubsection title="Providers">
										<VaultDetailRow
											fnLabel="getProviders"
											description="Registered yield providers."
										>
											{providerLabels.length === 0 ? (
												<span className="text-sm text-muted-foreground">
													{"\u2014"}
												</span>
											) : (
												<ul className="space-y-3 text-right">
													{providerLabels.map(({ address: a, name: n }) => (
														<li
															key={a}
															className="flex flex-col items-end gap-1 sm:flex-row sm:items-center sm:justify-end sm:gap-2"
														>
															<span className="text-sm font-medium">{n}</span>
															<ExplorerAddressValue
																address={a}
																chainId={chainId}
															/>
														</li>
													))}
												</ul>
											)}
										</VaultDetailRow>
									</VaultDetailSubsection>

									<VaultDetailSubsection title="Fees">
										<VaultDetailRow
											fnLabel="protocolFeeBps"
											description="Fee taken from harvested rewards."
										>
											<span className="font-mono text-sm tabular-nums">
												{protocolFeeBps != null
													? formatBpsWithPercent(protocolFeeBps)
													: "\u2014"}
											</span>
										</VaultDetailRow>
										<VaultDetailRow
											fnLabel="feeRecipient"
											description="Address receiving protocol fees."
										>
											{feeRecipient ? (
												<ExplorerAddressValue
													address={feeRecipient}
													chainId={chainId}
												/>
											) : (
												<span className="text-sm text-muted-foreground">
													{"\u2014"}
												</span>
											)}
										</VaultDetailRow>
									</VaultDetailSubsection>

									<VaultDetailSubsection title="Guardrails">
										<VaultDetailRow
											fnLabel="maxAllocationPerProvider"
											description="Max target allocation for a single provider."
										>
											<span className="font-mono text-sm tabular-nums">
												{maxAllocBps != null
													? formatBpsWithPercent(maxAllocBps)
													: "\u2014"}
											</span>
										</VaultDetailRow>
										<VaultDetailRow
											fnLabel="rebalanceCooldown"
											description="Minimum time between rebalances."
										>
											<span className="font-mono text-sm tabular-nums">
												{rebalanceCooldownSec != null
													? formatDurationSeconds(Number(rebalanceCooldownSec))
													: "\u2014"}
											</span>
										</VaultDetailRow>
										<VaultDetailRow
											fnLabel="allocationMargin"
											description="Allowed drift from target when using custom provider ratios."
										>
											<span className="font-mono text-sm tabular-nums">
												{allocationMarginBps != null
													? formatBpsWithPercent(allocationMarginBps)
													: "\u2014"}
											</span>
										</VaultDetailRow>
									</VaultDetailSubsection>

									<VaultDetailSubsection title="Architecture">
										<VaultDetailRow
											fnLabel="governanceTimelock"
											description="Timelock address for governance-controlled upgrades."
										>
											{governanceTimelock ? (
												<ExplorerAddressValue
													address={governanceTimelock}
													chainId={chainId}
												/>
											) : (
												<span className="text-sm text-muted-foreground">
													{"\u2014"}
												</span>
											)}
										</VaultDetailRow>
									</VaultDetailSubsection>
								</div>
							)}
						</div>
					</Collapsible.Content>
				</div>
			</Collapsible.Root>
		</section>
	);
}

function TransactionsSection({
	contractAddress,
	translations,
	txHistoryPageSize,
	optimisticTransaction,
}: {
	contractAddress: string;
	translations: VaultDetailTranslations;
	txHistoryPageSize: number;
	optimisticTransaction: OptimisticTransaction | null;
}) {
	return (
		<section>
			<Eyebrow as="h2" className="mb-3">
				{translations.page.transactions.title}
			</Eyebrow>
			<TransactionHistory
				translations={translations.components.transaction_history}
				pageSize={txHistoryPageSize}
				optimisticTransaction={optimisticTransaction}
				contractAddress={contractAddress}
			/>
		</section>
	);
}

export default function VaultDetail() {
	const page = usePage<VaultDetailProps & SharedProps>();
	const {
		contract,
		lastHarvest,
		nextHarvestAt,
		totalDistributed,
		txHistoryPageSize = 10,
		translations,
		user_has_role,
	} = page.props;
	const currentLocale = page.props.current_locale ?? "en";
	const backTarget = vaultDetailBackTargetFromUrl(page.url);
	const backHref = localizedPath(
		backTarget === "vaults" ? "/vaults" : "/portfolio",
		currentLocale,
	);
	const backLabel =
		backTarget === "vaults"
			? translations.navigation.vaults
			: translations.navigation.portfolio;

	const { tokenAddresses, vaultAddresses } = useAddresses();
	const [optimisticTransaction, setOptimisticTransaction] =
		useState<OptimisticTransaction | null>(null);

	const handleTransactionComplete = useCallback(
		(details: TransactionCompletedDetails) => {
			setOptimisticTransaction({
				type: details.type,
				amount: details.amount,
				asset: details.asset,
				txHash: details.txHash,
				claimTransaction: details.claimTransaction,
			});
		},
		[],
	);

	return (
		<Layout translations={translations}>
			<Head title={contract.name} />

			<VaultProvider
				vaultAddresses={vaultAddresses}
				tokenAddresses={tokenAddresses}
			>
				<div>
					<div className="mb-2">
						<Link
							href={backHref}
							className="inline-flex items-center gap-1.5 text-sm text-muted-foreground transition-colors hover:text-foreground"
						>
							<ArrowLeft className="size-4 shrink-0" aria-hidden />
							{backLabel}
						</Link>
					</div>
					<VaultHeader
						contract={contract}
						chainName="Ethereum"
						translations={translations}
					/>

					{/* Main content + action sidebar */}
					<div className="mt-6 grid grid-cols-1 gap-6 lg:grid-cols-[1fr_400px] sm:gap-8">
						{/* Left column: vault info */}
						<div className="space-y-6">
							<PositionSection
								contract={contract}
								translations={translations}
								onClaimComplete={handleTransactionComplete}
							/>

							<RewardsSection
								contract={contract}
								lastHarvest={lastHarvest}
								nextHarvestAt={nextHarvestAt}
								totalDistributed={totalDistributed}
								translations={translations}
							/>
						</div>

						{/* Right column: deposit/withdraw action card */}
						<div className="h-full lg:sticky lg:top-20">
							<VaultActionCard
								translations={translations}
								errorTranslations={translations.errors}
								vaultAddresses={vaultAddresses}
								tokenAddresses={tokenAddresses}
								underlyingAsset={contract.underlying_asset}
								pageVaultAddress={contract.address}
								pageVaultVersion={contract.version}
								pageUnderlyingTokenAddress={contract.underlying_token_address}
								onTransactionComplete={handleTransactionComplete}
							/>
						</div>
					</div>

					{/* Full-width sections below */}
					<div className="mt-12">
						<TransactionsSection
							contractAddress={contract.address}
							translations={translations}
							txHistoryPageSize={txHistoryPageSize}
							optimisticTransaction={optimisticTransaction}
						/>
					</div>

					<div className="mt-12">
						<ProviderAllocationTable
							contract={contract}
							translations={translations}
						/>
					</div>

					{user_has_role && (
						<div className="mt-4">
							<VaultOnChainDetailsSection contract={contract} />
						</div>
					)}
				</div>
			</VaultProvider>
		</Layout>
	);
}
