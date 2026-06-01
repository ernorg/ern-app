import type { Address } from "viem";
import { useChainId } from "wagmi";
import { isTestnet } from "@/lib/wagmi/wagmi.config";
import type { ErnTokenAddresses, ErnVaultAddresses } from "./types";

/**
 * Contract addresses by chain ID
 */

type ContractAddresses = {
	rewardsDistributor: Address;
	vaultAddresses: ErnVaultAddresses;
	tokenAddresses: ErnTokenAddresses;
};

const zeroAddress = "0x0000000000000000000000000000000000000000";

export const vaultAddresses: ErnVaultAddresses = {
	ernUSDC: (import.meta.env.VITE_ERN_USDC_ADDRESS || zeroAddress) as Address,
	ernUSDT: (import.meta.env.VITE_ERN_USDT_ADDRESS || zeroAddress) as Address,
	ernUSDCV2: (import.meta.env.VITE_ERN_USDCV2_ADDRESS ||
		zeroAddress) as Address,
	ernUSDTV2: (import.meta.env.VITE_ERN_USDTV2_ADDRESS ||
		zeroAddress) as Address,
};

export const tokenAddresses: ErnTokenAddresses = {
	usdc: (import.meta.env.VITE_USDC_ADDRESS || "") as Address,
	usdt: (import.meta.env.VITE_USDT_ADDRESS || "") as Address,
	wbtc: (import.meta.env.VITE_WBTC_ADDRESS || "") as Address,
};

export const rewardsDistributor = (import.meta.env
	.VITE_REWARDS_DISTRIBUTOR_ADDRESS || "") as Address;

const baseAddresses: ContractAddresses = {
	rewardsDistributor,
	vaultAddresses,
	tokenAddresses,
};

const addressesByChain: Record<number, ContractAddresses> = isTestnet
	? {
			31337: baseAddresses,
			1: baseAddresses,
		}
	: {
			1: baseAddresses,
		};

/**
 * Hook to get contract addresses for the current chain
 * @throws Error if chain is not supported
 */
export function useAddresses(): ContractAddresses {
	const chainId = useChainId();
	const addresses = addressesByChain[chainId];

	if (!addresses) {
		throw new Error(`Unsupported chain: ${chainId}`);
	}

	return addresses;
}

/**
 * Supported vault types
 */
export type VaultType = "USDC" | "USDT";

/**
 * Token decimals by type
 */
export const TOKEN_DECIMALS = {
	USDC: 6,
	USDT: 6,
	wBTC: 8,
} as const;
