/// <reference types="vite/client" />

interface ImportMetaEnv {
	readonly VITE_APP_NAME: string;
	readonly VITE_WALLET_CONNECT_PROJECT_ID: string;
	readonly VITE_ETH_RPC_URL?: string;
	readonly VITE_CHAIN_ENV?: "mainnet" | "testnet";
	readonly VITE_ERN_USDC_ADDRESS?: string;
	readonly VITE_ERN_USDT_ADDRESS?: string;
	readonly VITE_ERN_USDCV2_ADDRESS?: string;
	readonly VITE_ERN_USDTV2_ADDRESS?: string;
	readonly VITE_USDC_ADDRESS?: string;
	readonly VITE_USDT_ADDRESS?: string;
	readonly VITE_WBTC_ADDRESS?: string;
	readonly VITE_REWARDS_DISTRIBUTOR_ADDRESS?: string;
	readonly VITE_REWARDS_DISTRIBUTOR_START_BLOCK?: string;
}

interface ImportMeta {
	readonly env: ImportMetaEnv;
	glob<T = unknown>(
		pattern: string,
		options?: { eager?: boolean },
	): Record<string, T>;
}
