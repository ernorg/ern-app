import { useMemo } from "react";
import type { Address } from "viem";
import { useAccount, useReadContracts } from "wagmi";
import { ernAbi, ernVaultV2Abi, providerAbi } from "@/wagmi.generated";

/** Mirrors `TrailingApy::ChainProviderCanonicalMap::CHAIN_TO_CANONICAL` for APY lookup. */
const CHAIN_LABEL_TO_CANONICAL_YIELD_PROVIDER: Record<string, string> = {
	aave: "aave",
	spark: "spark",
	hodl: "hodl",
	"Ern Provider - AaveV3": "aave",
	"Ern Provider - Spark": "spark",
	"Reserve Provider": "hodl",
	"Ern Provider - Mock": "aave",
};

/** Maps on-chain `IProvider.name()` (or short labels) to canonical yield provider slugs. */
export function canonicalYieldProviderFromChainLabel(label: string): string {
	const key = label.trim();
	return CHAIN_LABEL_TO_CANONICAL_YIELD_PROVIDER[key] ?? key;
}

/** Net trailing APY for a chain provider row, from serialized `provider_allocations[].current_apy`. */
export function providerAllocationCurrentApy(
	allocations: Array<{
		provider: string;
		provider_label?: string | null;
		current_apy?: number | null;
	}>,
	chainProviderName: string,
): number | null {
	const trimmed = chainProviderName.trim();
	const canonical = canonicalYieldProviderFromChainLabel(trimmed);
	const row = allocations.find(
		(a) => a.provider === canonical || a.provider_label?.trim() === trimmed,
	);
	const v = row?.current_apy;
	return v != null ? v : null;
}

/** Human-readable provider name from chain (`provider_label`); falls back to canonical `provider`. */
export function providerAllocationDisplayLabel(a: {
	provider: string;
	provider_label?: string | null;
}): string {
	const label = a.provider_label?.trim();
	return label || a.provider;
}

export interface ContractInfo {
	name: string;
	slug: string;
	address: string;
	/** Underlying ERC20; from Contract#underlying_address (VITE_USDC_ADDRESS / USDT) */
	underlying_token_address?: string | null;
	version: number;
	underlying_asset: string;
	counterparty_asset: string;
	decimals: number;
	active: boolean;
	deprecated: boolean;
	current_apy: number | null;
	apy_7_days: number | null;
	apy_30_days: number | null;
	apy_90_days: number | null;
	total_assets_usd: number | string | null;
	provider_allocations: Array<{
		provider: string;
		weight_bps: number;
		provider_label?: string | null;
		/** Net % after yield fee; from API (`Contract#provider_allocations_with_current_apy`). */
		current_apy?: number | null;
	}>;
}

export interface OnChainProvider {
	address: string;
	name: string;
	weight_bps: number;
}

export interface VaultPosition {
	contract: ContractInfo;
	/** Deposited balance in underlying asset units */
	balance: bigint;
	claimable: bigint;
	providers: OnChainProvider[];
}

export interface UsePortfolioPositionsReturn {
	positions: VaultPosition[];
	totalClaimable: bigint;
	isLoading: boolean;
	error: Error | null;
	refetch: () => void;
}

const STALE_TIME = 30_000;
const PROVIDER_STALE_TIME = 5 * 60_000;

function toBigInt(result: { status: string; result?: unknown }): bigint {
	if (result.status === "success" && result.result != null) {
		return result.result as unknown as bigint;
	}
	return 0n;
}

function toAddressArray(
	result: { status: string; result?: unknown } | undefined,
): Address[] {
	if (result?.status === "success" && Array.isArray(result.result)) {
		return result.result as Address[];
	}
	return [];
}

function buildPrimaryCalls(contracts: ContractInfo[], userAddress: Address) {
	return contracts.flatMap((contract) => {
		const address = contract.address as Address;
		const isV1 = contract.version === 1;
		const abi = isV1 ? ernAbi : ernVaultV2Abi;
		const claimableFn = isV1 ? "claimableYield" : "earned";

		return [
			{ address, abi, functionName: "balanceOf", args: [userAddress] },
			{ address, abi, functionName: claimableFn, args: [userAddress] },
		];
	});
}

function buildConvertCalls(
	contracts: ContractInfo[],
	shares: (bigint | undefined)[],
) {
	// biome-ignore lint/suspicious/noExplicitAny: wagmi contract call typing
	const calls: any[] = [];
	for (let i = 0; i < contracts.length; i++) {
		if (contracts[i].version === 1) continue;
		calls.push({
			address: contracts[i].address as Address,
			abi: ernVaultV2Abi,
			functionName: "convertToAssets",
			args: [shares[i] ?? 0n],
		});
	}
	return calls;
}

function buildGetProvidersCalls(contracts: ContractInfo[]) {
	// biome-ignore lint/suspicious/noExplicitAny: wagmi contract call typing
	const calls: any[] = [];
	for (const contract of contracts) {
		if (contract.version === 1) continue;
		calls.push({
			address: contract.address as Address,
			abi: ernVaultV2Abi,
			functionName: "getProviders",
		});
	}
	return calls;
}

function buildProviderDetailCalls(
	contracts: ContractInfo[],
	providersByVault: Map<string, Address[]>,
) {
	// biome-ignore lint/suspicious/noExplicitAny: wagmi contract call typing
	const calls: any[] = [];
	for (const contract of contracts) {
		if (contract.version === 1) continue;
		const providers = providersByVault.get(contract.address) ?? [];
		for (const provider of providers) {
			calls.push({
				address: provider,
				abi: providerAbi,
				functionName: "name",
			});
			calls.push({
				address: contract.address as Address,
				abi: ernVaultV2Abi,
				functionName: "targetAllocation",
				args: [provider],
			});
		}
	}
	return calls;
}

export function usePortfolioPositions(
	contracts: ContractInfo[],
): UsePortfolioPositionsReturn {
	const { address: userAddress, isConnected } = useAccount();
	const enabled = isConnected && !!userAddress && contracts.length > 0;

	// --- Phase 1: balanceOf + claimable for all contracts ---
	const primaryCalls =
		isConnected && userAddress ? buildPrimaryCalls(contracts, userAddress) : [];

	const {
		data: primaryData,
		isLoading: isPrimaryLoading,
		error: primaryError,
		refetch: refetchPrimary,
	} = useReadContracts({
		// biome-ignore lint/suspicious/noExplicitAny: wagmi deep type instantiation workaround
		contracts: primaryCalls as any,
		query: { enabled, staleTime: STALE_TIME },
	});

	// --- Phase 2: convertToAssets for V2 shares ---
	const sharesPerContract = contracts.map((_, i) => {
		const result = primaryData?.[i * 2];
		if (result && result.status === "success") {
			return result.result as unknown as bigint;
		}
		return undefined;
	});

	const hasV2 = contracts.some((c) => c.version !== 1);
	const convertCalls = hasV2
		? buildConvertCalls(contracts, sharesPerContract)
		: [];

	const {
		data: convertData,
		isLoading: isConvertLoading,
		refetch: refetchConvert,
	} = useReadContracts({
		contracts: convertCalls,
		query: {
			enabled: enabled && hasV2 && !!primaryData,
			staleTime: STALE_TIME,
		},
	});

	// --- Phase 3: getProviders() for V2 contracts ---
	const getProvidersCalls = useMemo(
		() => buildGetProvidersCalls(contracts),
		[contracts],
	);

	const {
		data: providersData,
		isLoading: isProvidersLoading,
		refetch: refetchProviders,
	} = useReadContracts({
		contracts: getProvidersCalls,
		query: {
			enabled: hasV2,
			staleTime: PROVIDER_STALE_TIME,
		},
	});

	const providersByVault = useMemo(() => {
		const map = new Map<string, Address[]>();
		if (!providersData) return map;
		let idx = 0;
		for (const contract of contracts) {
			if (contract.version === 1) continue;
			map.set(contract.address, toAddressArray(providersData[idx]));
			idx++;
		}
		return map;
	}, [providersData, contracts]);

	// --- Phase 4: Provider.name() + targetAllocation() for V2 ---
	const detailCalls = useMemo(
		() => buildProviderDetailCalls(contracts, providersByVault),
		[contracts, providersByVault],
	);

	const hasProviderAddresses = providersByVault.size > 0;

	const {
		data: detailData,
		isLoading: isDetailLoading,
		refetch: refetchDetail,
	} = useReadContracts({
		contracts: detailCalls,
		query: {
			enabled: hasV2 && hasProviderAddresses,
			staleTime: PROVIDER_STALE_TIME,
		},
	});

	// Build resolved providers per V2 vault
	const resolvedProviders = useMemo(() => {
		const map = new Map<string, OnChainProvider[]>();
		if (!detailData) return map;
		let idx = 0;
		for (const contract of contracts) {
			if (contract.version === 1) continue;
			const addrs = providersByVault.get(contract.address) ?? [];
			const providers: OnChainProvider[] = [];
			for (const addr of addrs) {
				const nameResult = detailData[idx];
				const allocResult = detailData[idx + 1];
				const name =
					nameResult?.status === "success"
						? (nameResult.result as string)
						: addr;
				const weightBps =
					allocResult?.status === "success"
						? Number(allocResult.result as unknown as bigint)
						: 0;
				providers.push({
					address: addr,
					name,
					weight_bps: weightBps,
				});
				idx += 2;
			}
			map.set(contract.address, providers);
		}
		return map;
	}, [detailData, contracts, providersByVault]);

	// --- Assemble positions ---
	const positions: VaultPosition[] = [];
	let totalClaimable = 0n;

	if (primaryData) {
		let convertIdx = 0;
		for (let i = 0; i < contracts.length; i++) {
			const contract = contracts[i];
			const sharesResult = primaryData[i * 2];
			const claimableResult = primaryData[i * 2 + 1];

			const shares = sharesResult ? toBigInt(sharesResult) : 0n;
			const claimable = claimableResult ? toBigInt(claimableResult) : 0n;

			let balance: bigint;
			if (contract.version === 1) {
				balance = shares;
			} else {
				const convertResult = convertData?.[convertIdx];
				balance = convertResult ? toBigInt(convertResult) : shares;
				convertIdx++;
			}

			totalClaimable += claimable;

			if (balance > 0n || claimable > 0n) {
				const providers =
					contract.version === 1
						? contract.provider_allocations.map((a) => ({
								address: "",
								name: providerAllocationDisplayLabel(a),
								weight_bps: a.weight_bps,
							}))
						: (resolvedProviders.get(contract.address) ?? []);

				positions.push({ contract, balance, claimable, providers });
			}
		}
	}

	const isLoading =
		isPrimaryLoading ||
		(hasV2 && isConvertLoading) ||
		(hasV2 && isProvidersLoading) ||
		(hasV2 && hasProviderAddresses && isDetailLoading);

	const refetch = () => {
		refetchPrimary();
		refetchConvert();
		refetchProviders();
		refetchDetail();
	};

	return {
		positions,
		totalClaimable,
		isLoading,
		error: primaryError ?? null,
		refetch,
	};
}
