import { useEffect, useMemo } from "react";
import { type Address, isAddress } from "viem";
import { useAccount, useReadContracts } from "wagmi";
import { erc20Abi, useWriteErc20Approve } from "@/wagmi.generated";
import { TOKEN_DECIMALS, type VaultType } from "../addresses";
import type { TokenBalance } from "../types";

// Cache times for different data types
const STALE_TIME = {
	/** Balance/allowance - relatively fresh (30s) */
	balance: 30_000,
	/** Decimals are immutable - cache indefinitely (24h) */
	decimals: 24 * 60 * 60_000,
} as const;

interface UseTokenBalanceOptions {
	/** Token contract address */
	tokenAddress: Address;
	/** Spender address for allowance check (e.g., vault contract) */
	spenderAddress?: Address;
	/** Whether to enable queries (default: true when connected) */
	enabled?: boolean;
	/** Used when decimals() read fails or is unavailable so balanceOf can still be shown */
	knownDecimals?: number;
}

interface UseTokenBalanceReturn {
	/** Token balance data */
	balance: TokenBalance | undefined;
	/** Loading state */
	isLoading: boolean;
	/** Error from reads */
	error: Error | null;
	/** Refetch balance and allowance */
	refetch: () => void;
	/** Approve spender to spend tokens */
	approve: ReturnType<typeof useWriteErc20Approve>;
	/** Check if current allowance is sufficient for amount */
	hasAllowance: (amount: bigint) => boolean;
}

/**
 * Hook to get wallet token balance and allowance for a specific token
 * Uses batched multicall reads for efficiency
 */
export function useTokenBalance({
	tokenAddress,
	spenderAddress,
	enabled: enabledProp,
	knownDecimals,
}: UseTokenBalanceOptions): UseTokenBalanceReturn {
	const { address: userAddress, isConnected } = useAccount();
	const enabled = enabledProp ?? isConnected;

	// Only include allowance in the batch when args are complete — undefined args can break multicall reads.
	const balanceAllowanceContracts = useMemo(
		() =>
			!userAddress
				? []
				: [
						{
							address: tokenAddress,
							abi: erc20Abi,
							functionName: "balanceOf" as const,
							args: [userAddress] as const,
						},
						...(spenderAddress
							? [
									{
										address: tokenAddress,
										abi: erc20Abi,
										functionName: "allowance" as const,
										args: [userAddress, spenderAddress] as const,
									},
								]
							: []),
					],
		[tokenAddress, userAddress, spenderAddress],
	);

	const balanceAllowanceEnabled =
		enabled && !!userAddress && balanceAllowanceContracts.length > 0;

	const {
		data: tokenData,
		isLoading: isLoadingToken,
		error: tokenError,
		refetch: refetchToken,
	} = useReadContracts({
		contracts: balanceAllowanceContracts,
		query: {
			enabled: balanceAllowanceEnabled,
			staleTime: STALE_TIME.balance,
		},
	});

	// Separate read for decimals with long cache (immutable value)
	const { data: decimalsData, isLoading: isLoadingDecimals } = useReadContracts(
		{
			contracts: [
				{
					address: tokenAddress,
					abi: erc20Abi,
					functionName: "decimals",
				},
			],
			query: {
				enabled,
				// Decimals never change, cache for 24 hours
				staleTime: STALE_TIME.decimals,
				gcTime: STALE_TIME.decimals,
			},
		},
	);

	// Approve hook
	const approve = useWriteErc20Approve();

	// Combine loading states
	const isLoading = isLoadingToken || isLoadingDecimals;

	// Combine errors
	const error = tokenError || null;

	// Extract data from batched results
	const balanceResult = tokenData?.[0];
	const allowanceResult = spenderAddress ? tokenData?.[1] : undefined;
	const decimalsResult = decimalsData?.[0];

	const resolvedDecimals =
		decimalsResult?.status === "success"
			? (decimalsResult.result as number)
			: knownDecimals;

	// Build balance object once balanceOf succeeds; prefer on-chain decimals, else knownDecimals
	const balance: TokenBalance | undefined =
		balanceResult?.status === "success" && resolvedDecimals !== undefined
			? {
					balance: balanceResult.result as bigint,
					allowance:
						spenderAddress && allowanceResult?.status === "success"
							? (allowanceResult.result as bigint)
							: 0n,
					decimals: resolvedDecimals,
				}
			: undefined;

	useEffect(() => {
		if (!import.meta.env.DEV) return;
		const d = decimalsData?.[0];
		if (
			d?.status === "failure" &&
			enabled &&
			isAddress(tokenAddress) &&
			tokenAddress !== "0x0000000000000000000000000000000000000000"
		) {
			console.warn(
				`[platform] decimals() reverted at ${tokenAddress}. ` +
					"For Anvil, set VITE_USDC_ADDRESS / VITE_USDT_ADDRESS / VITE_WBTC_ADDRESS from " +
					'forge script Dev.s.sol section "Vite env" (USDC must be usdc.asset, not the first address).',
			);
		}
	}, [decimalsData, enabled, tokenAddress]);

	// Refetch balance and allowance (not decimals - it's immutable)
	const refetch = () => {
		refetchToken();
	};

	// Check if allowance is sufficient
	const hasAllowance = (amount: bigint): boolean => {
		if (!balance) return false;
		return balance.allowance >= amount;
	};

	return {
		balance,
		isLoading,
		error,
		refetch,
		approve,
		hasAllowance,
	};
}

/**
 * Hook to get wallet balances for USDC and USDT
 */
export function useWalletBalances(
	usdcAddress: Address,
	usdtAddress: Address,
	wbtcAddress: Address,
) {
	const usdc = useTokenBalance({
		tokenAddress: usdcAddress,
		knownDecimals: TOKEN_DECIMALS.USDC,
	});
	const usdt = useTokenBalance({
		tokenAddress: usdtAddress,
		knownDecimals: TOKEN_DECIMALS.USDT,
	});
	const wbtc = useTokenBalance({
		tokenAddress: wbtcAddress,
		knownDecimals: TOKEN_DECIMALS.wBTC,
	});

	const isLoading = usdc.isLoading || usdt.isLoading || wbtc.isLoading;

	const refetch = () => {
		usdc.refetch();
		usdt.refetch();
		wbtc.refetch();
	};

	return {
		usdc,
		usdt,
		wbtc,
		isLoading,
		refetch,
	};
}

/**
 * Hook specifically for deposit flow - gets token balance and allowance for vault
 */
export function useDepositToken(
	vaultType: VaultType,
	tokenAddress: Address,
	vaultAddress: Address,
) {
	const tokenBalance = useTokenBalance({
		tokenAddress,
		spenderAddress: vaultAddress,
		knownDecimals: TOKEN_DECIMALS[vaultType],
	});

	const decimals = TOKEN_DECIMALS[vaultType];

	return {
		...tokenBalance,
		decimals,
		vaultType,
		vaultAddress,
	};
}
