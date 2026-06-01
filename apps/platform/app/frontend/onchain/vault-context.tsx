"use client";

import { createContext, type ReactNode, useContext } from "react";
import { isAddress } from "viem";
import {
	type ErnTokenAddresses,
	type ErnVaultAddresses,
	formatTokenAmount,
	formatTokenAmountForInput,
	TOKEN_DECIMALS,
	useErnVault,
	useTokenBalance,
} from "@/onchain";

/**
 * Vault data for a single vault
 */
type VaultData = ReturnType<typeof useErnVault>;

/**
 * Token data for a single token
 */
type TokenData = ReturnType<typeof useTokenBalance>;

/**
 * Combined vault context value
 */
interface VaultContextValue {
	/** USDC vault data */
	usdcVault: VaultData;
	/** USDT vault data */
	usdtVault: VaultData;
	/** USDC token balance and allowance */
	usdcToken: TokenData;
	/** USDT token balance and allowance */
	usdtToken: TokenData;
	/** Whether any vault data is loading */
	isLoading: boolean;
	/** Formatted deposited USDC balance (with commas) */
	depositedUsdc: string;
	/** Formatted deposited USDT balance (with commas) */
	depositedUsdt: string;
	/** Raw deposited USDC balance for input fields */
	depositedUsdcRaw: string;
	/** Raw deposited USDT balance for input fields */
	depositedUsdtRaw: string;
	/** Raw earned wBTC (combined from both vaults) */
	earnedWbtc: bigint;
	/** Formatted earned wBTC (with commas) */
	earnedWbtcFormatted: string;
	/** Raw earned wBTC for input fields */
	earnedWbtcRaw: string;
	/** Refetch all vault and token data */
	refetchAll: () => void;
}

const VaultContext = createContext<VaultContextValue | null>(null);

interface VaultProviderProps {
	children: ReactNode;
	vaultAddresses: ErnVaultAddresses;
	tokenAddresses: ErnTokenAddresses;
}

/**
 * Provider component that shares vault state across deposit/withdraw components
 * This prevents duplicate contract reads and keeps state in sync
 */
export function VaultProvider({
	children,
	vaultAddresses,
	tokenAddresses,
}: VaultProviderProps) {
	const zeroAddress = "0x0000000000000000000000000000000000000000";
	const usdcTokenAddress = isAddress(tokenAddresses.usdc)
		? tokenAddresses.usdc
		: zeroAddress;
	const usdtTokenAddress = isAddress(tokenAddresses.usdt)
		? tokenAddresses.usdt
		: zeroAddress;
	const hasValidUsdcToken = isAddress(tokenAddresses.usdc);
	const hasValidUsdtToken = isAddress(tokenAddresses.usdt);

	// Vault hooks for reading balances
	const usdcVault = useErnVault({ vaultAddress: vaultAddresses.ernUSDC });
	const usdtVault = useErnVault({ vaultAddress: vaultAddresses.ernUSDT });

	// Token balance hooks for wallet balances and allowances
	const usdcToken = useTokenBalance({
		tokenAddress: usdcTokenAddress,
		spenderAddress: vaultAddresses.ernUSDC,
		enabled: hasValidUsdcToken,
		knownDecimals: TOKEN_DECIMALS.USDC,
	});
	const usdtToken = useTokenBalance({
		tokenAddress: usdtTokenAddress,
		spenderAddress: vaultAddresses.ernUSDT,
		enabled: hasValidUsdtToken,
		knownDecimals: TOKEN_DECIMALS.USDT,
	});

	// Loading state
	const isLoading =
		usdcVault.isLoading ||
		usdtVault.isLoading ||
		usdcToken.isLoading ||
		usdtToken.isLoading;

	// Deposited balances from vaults (formatted for display)
	const depositedUsdc = usdcVault.position
		? formatTokenAmount(usdcVault.position.balance, TOKEN_DECIMALS.USDC)
		: "0";
	const depositedUsdt = usdtVault.position
		? formatTokenAmount(usdtVault.position.balance, TOKEN_DECIMALS.USDT)
		: "0";
	// Raw values for input fields (no commas)
	const depositedUsdcRaw = usdcVault.position
		? formatTokenAmountForInput(usdcVault.position.balance, TOKEN_DECIMALS.USDC)
		: "0";
	const depositedUsdtRaw = usdtVault.position
		? formatTokenAmountForInput(usdtVault.position.balance, TOKEN_DECIMALS.USDT)
		: "0";
	const earnedWbtc =
		(usdcVault.position?.claimableYield ?? 0n) +
		(usdtVault.position?.claimableYield ?? 0n);
	const earnedWbtcFormatted = formatTokenAmount(
		earnedWbtc,
		TOKEN_DECIMALS.wBTC,
		8,
	);
	const earnedWbtcRaw = formatTokenAmountForInput(
		earnedWbtc,
		TOKEN_DECIMALS.wBTC,
	);

	// Refetch all data
	const refetchAll = () => {
		usdcVault.refetch();
		usdtVault.refetch();
		usdcToken.refetch();
		usdtToken.refetch();
	};

	const value: VaultContextValue = {
		usdcVault,
		usdtVault,
		usdcToken,
		usdtToken,
		isLoading,
		depositedUsdc,
		depositedUsdt,
		depositedUsdcRaw,
		depositedUsdtRaw,
		earnedWbtc,
		earnedWbtcFormatted,
		earnedWbtcRaw,
		refetchAll,
	};

	return (
		<VaultContext.Provider value={value}>{children}</VaultContext.Provider>
	);
}

/**
 * Hook to access shared vault state
 * Must be used within a VaultProvider
 */
export function useVaults(): VaultContextValue {
	const context = useContext(VaultContext);
	if (!context) {
		throw new Error("useVaults must be used within a VaultProvider");
	}
	return context;
}
