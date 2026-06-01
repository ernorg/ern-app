import { type AppKitNetwork, mainnet, sepolia } from "@reown/appkit/networks";
import { createAppKit } from "@reown/appkit/react";
import { WagmiAdapter } from "@reown/appkit-adapter-wagmi";
import { fallback, http } from "wagmi";

// Decouple chain targeting from Vite build mode so a production build
// on Render can still point at a remote Anvil testnet.
const chainEnv =
	import.meta.env.VITE_CHAIN_ENV ||
	(import.meta.env.DEV ? "testnet" : "mainnet");
export const isTestnet = chainEnv === "testnet";

const anvilRpcUrl = import.meta.env.VITE_ETH_RPC_URL || "http://127.0.0.1:8545";

const anvil = {
	id: 31337 as const,
	name: "Anvil Local",
	nativeCurrency: { name: "Ether", symbol: "ETH", decimals: 18 },
	rpcUrls: {
		default: { http: [anvilRpcUrl] },
	},
} satisfies AppKitNetwork;

// Get Reown (formerly WalletConnect) project ID.
const projectId = import.meta.env.VITE_WALLET_CONNECT_PROJECT_ID || "";

if (!projectId && !isTestnet && import.meta.env.PROD) {
	throw new Error(
		"VITE_WALLET_CONNECT_PROJECT_ID is required in production. " +
			"Get one at https://cloud.reown.com",
	);
}

const testnetNetworks: [AppKitNetwork, ...AppKitNetwork[]] = [anvil, sepolia];
const prodNetworks: [AppKitNetwork, ...AppKitNetwork[]] = [mainnet];
const networks = isTestnet ? testnetNetworks : prodNetworks;

// Batch settings for multicall optimization
// This batches multiple contract reads into a single multicall request
// Also adds retryCount and retryDelay for resilience against transient failures
const batchConfig = {
	batch: { batchSize: 100, wait: 10 },
	retryCount: 3,
	retryDelay: 150,
};

// Get custom RPC URL from environment (optional)
// Falls back to public RPCs if not set
const customRpcUrl = import.meta.env.VITE_ETH_RPC_URL;

// Public RPC fallbacks for mainnet (in order of preference)
// These are free public endpoints with varying rate limits
const mainnetFallbackUrls = [
	"https://eth.llamarpc.com",
	"https://rpc.ankr.com/eth",
	"https://ethereum.publicnode.com",
];

// Create mainnet transport with fallback support
// If VITE_ETH_RPC_URL is set (e.g., Alchemy), use it as primary
// Otherwise, use public RPCs with automatic failover
const mainnetTransport = customRpcUrl
	? fallback([
			http(customRpcUrl, batchConfig),
			...mainnetFallbackUrls.map((url) => http(url, batchConfig)),
		])
	: fallback(mainnetFallbackUrls.map((url) => http(url, batchConfig)));

// Create Wagmi Adapter for AppKit
const wagmiAdapter = new WagmiAdapter({
	networks,
	projectId,
	ssr: false,
	transports: isTestnet
		? {
				[anvil.id]: http(anvilRpcUrl, batchConfig),
				[sepolia.id]: http(undefined, batchConfig),
			}
		: {
				[mainnet.id]: mainnetTransport,
			},
});

// Initialize AppKit modal (called once at module load, outside React components)
createAppKit({
	adapters: [wagmiAdapter],
	networks,
	projectId,
	metadata: {
		name: "Ern App",
		description: "Earn more, Ern better.",
		url: import.meta.env.VITE_APP_URL || "https://use.ern.app",
		icons: ["/icon.png"],
	},
	features: {
		analytics: false,
		swaps: false,
		onramp: false,
		send: false,
		receive: false,
		connectMethodsOrder: ["wallet"],
	},
	themeVariables: {
		"--apkt-font-family": "Inter, system-ui, sans-serif",
	},
	enableWalletGuide: false,
	featuredWalletIds: [
		"c57ca95b47569778a828d19178114f4db188b89b763c899ba0be274e97267d96", // MetaMask
		"fd20dc426fb37566d803205b19bbc1d4096b248ac04548e18e4a0194adfc29f4", // Coinbase Wallet
	],
	allWallets: "SHOW",
});

// Export wagmi config for use in WagmiProvider and hooks
export const config = wagmiAdapter.wagmiConfig;

// Export chain ID for use elsewhere
export const defaultChainId = isTestnet ? anvil.id : mainnet.id;
