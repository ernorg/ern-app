import type { Address } from "viem";
import { useAccount, useReadContracts } from "wagmi";
import {
	ernAbi,
	useReadErnApplicableFee,
	useWriteErnClaimYield,
	useWriteErnDeposit,
	useWriteErnWithdraw,
} from "@/wagmi.generated";
import type { ApplicableFee, VaultPosition, VaultState } from "../types";

// Cache times for different data types
const STALE_TIME = {
	/** User position data - relatively fresh (30s) */
	position: 30_000,
	/** Global vault state - moderate freshness (60s) */
	vaultState: 60_000,
	/** Static config like lockPeriod, withdrawFee - long cache (5min) */
	staticConfig: 5 * 60_000,
} as const;

interface UseErnVaultOptions {
	/** Vault contract address */
	vaultAddress: Address;
	/** Whether to enable queries (default: true when connected) */
	enabled?: boolean;
}

interface UseErnVaultReturn {
	/** User's position in the vault */
	position: VaultPosition | undefined;
	/** Global vault state */
	vaultState: VaultState | undefined;
	/** Loading state for reads */
	isLoading: boolean;
	/** Error from reads */
	error: Error | null;
	/** Refetch all data */
	refetch: () => void;
	/** Deposit function */
	deposit: ReturnType<typeof useWriteErnDeposit>;
	/** Withdraw function */
	withdraw: ReturnType<typeof useWriteErnWithdraw>;
	/** Claim yield function */
	claimYield: ReturnType<typeof useWriteErnClaimYield>;
	/** Calculate applicable fee for withdrawal */
	useApplicableFee: (amount: bigint) => ApplicableFee | undefined;
}

/**
 * Hook to interact with an Ern vault contract
 * Uses batched multicall reads for efficiency
 */
export function useErnVault({
	vaultAddress,
	enabled: enabledProp,
}: UseErnVaultOptions): UseErnVaultReturn {
	const { address: userAddress, isConnected } = useAccount();
	const enabled = enabledProp ?? isConnected;

	// Batched read for user position data (5 calls -> 1 multicall)
	const {
		data: positionData,
		isLoading: isLoadingPosition,
		error: positionError,
		refetch: refetchPosition,
	} = useReadContracts({
		contracts: [
			{
				address: vaultAddress,
				abi: ernAbi,
				functionName: "balanceOf",
				args: userAddress ? [userAddress] : undefined,
			},
			{
				address: vaultAddress,
				abi: ernAbi,
				functionName: "claimableYield",
				args: userAddress ? [userAddress] : undefined,
			},
			{
				address: vaultAddress,
				abi: ernAbi,
				functionName: "isLocked",
				args: userAddress ? [userAddress] : undefined,
			},
			{
				address: vaultAddress,
				abi: ernAbi,
				functionName: "isHardLocked",
				args: userAddress ? [userAddress] : undefined,
			},
			{
				address: vaultAddress,
				abi: ernAbi,
				functionName: "unlockTime",
				args: userAddress ? [userAddress] : undefined,
			},
		],
		query: {
			enabled: enabled && !!userAddress,
			staleTime: STALE_TIME.position,
		},
	});

	// Batched read for global vault state (4 calls -> 1 multicall)
	const {
		data: vaultStateData,
		isLoading: isLoadingVaultState,
		error: vaultStateError,
		refetch: refetchVaultState,
	} = useReadContracts({
		contracts: [
			{
				address: vaultAddress,
				abi: ernAbi,
				functionName: "totalAssets",
			},
			{
				address: vaultAddress,
				abi: ernAbi,
				functionName: "totalSupply",
			},
			{
				address: vaultAddress,
				abi: ernAbi,
				functionName: "withdrawFee",
			},
			{
				address: vaultAddress,
				abi: ernAbi,
				functionName: "lockPeriod",
			},
		],
		query: {
			enabled,
			// Static config values change rarely, use longer cache
			staleTime: STALE_TIME.staticConfig,
		},
	});

	// Write hooks
	const deposit = useWriteErnDeposit();
	const withdraw = useWriteErnWithdraw();
	const claimYield = useWriteErnClaimYield();

	// Combine loading states
	const isLoading = isLoadingPosition || isLoadingVaultState;

	// Combine errors
	const error = positionError || vaultStateError || null;

	// Extract position data from batched result
	const position: VaultPosition | undefined =
		positionData &&
		positionData[0]?.status === "success" &&
		positionData[1]?.status === "success" &&
		positionData[2]?.status === "success" &&
		positionData[3]?.status === "success" &&
		positionData[4]?.status === "success"
			? {
					balance: positionData[0].result as bigint,
					claimableYield: positionData[1].result as bigint,
					isLocked: positionData[2].result as boolean,
					isHardLocked: positionData[3].result as boolean,
					unlockTime: positionData[4].result as bigint,
				}
			: undefined;

	// Extract vault state from batched result
	const vaultState: VaultState | undefined =
		vaultStateData &&
		vaultStateData[0]?.status === "success" &&
		vaultStateData[1]?.status === "success" &&
		vaultStateData[2]?.status === "success" &&
		vaultStateData[3]?.status === "success"
			? {
					totalAssets: vaultStateData[0].result as bigint,
					totalSupply: vaultStateData[1].result as bigint,
					withdrawFee: vaultStateData[2].result as bigint,
					lockPeriod: vaultStateData[3].result as bigint,
				}
			: undefined;

	// Refetch all data
	const refetch = () => {
		refetchPosition();
		refetchVaultState();
	};

	// Hook to calculate applicable fee for a withdrawal amount
	const useApplicableFee = (amount: bigint): ApplicableFee | undefined => {
		const { data } = useReadErnApplicableFee({
			address: vaultAddress,
			args: userAddress ? [userAddress, amount] : undefined,
			query: { enabled: enabled && !!userAddress && amount > 0n },
		});

		if (!data) return undefined;

		return {
			amountAfterFee: data[0],
			feeAmount: data[1],
		};
	};

	return {
		position,
		vaultState,
		isLoading,
		error,
		refetch,
		deposit,
		withdraw,
		claimYield,
		useApplicableFee,
	};
}

/**
 * Hook to get combined data from both USDC and USDT vaults
 */
export function useCombinedVaults(
	usdcVaultAddress: Address,
	usdtVaultAddress: Address,
) {
	const usdcVault = useErnVault({ vaultAddress: usdcVaultAddress });
	const usdtVault = useErnVault({ vaultAddress: usdtVaultAddress });

	// Combined claimable yield from both vaults
	const totalClaimableYield =
		(usdcVault.position?.claimableYield ?? 0n) +
		(usdtVault.position?.claimableYield ?? 0n);

	// Combined vault balances
	const totalUsdcBalance = usdcVault.position?.balance ?? 0n;
	const totalUsdtBalance = usdtVault.position?.balance ?? 0n;

	// Loading state
	const isLoading = usdcVault.isLoading || usdtVault.isLoading;

	// Refetch both
	const refetch = () => {
		usdcVault.refetch();
		usdtVault.refetch();
	};

	return {
		usdcVault,
		usdtVault,
		totalClaimableYield,
		totalUsdcBalance,
		totalUsdtBalance,
		isLoading,
		refetch,
	};
}
