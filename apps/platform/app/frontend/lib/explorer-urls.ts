const EXPLORER_URLS: Record<number, string> = {
	1: "https://etherscan.io",
	11155111: "https://sepolia.etherscan.io",
	31337: "", // Local Anvil has no explorer
};

/**
 * Get block explorer base URL for a chain
 */
export function getExplorerBaseUrl(chainId: number): string {
	return EXPLORER_URLS[chainId] || "https://etherscan.io";
}

/**
 * Get transaction URL for a chain
 */
export function getExplorerTxUrl(
	txHash: string,
	chainId: number,
): string | null {
	const baseUrl = EXPLORER_URLS[chainId];
	if (!baseUrl) return null; // No explorer for local chain
	return `${baseUrl}/tx/${txHash}`;
}

export function getExplorerUrl(
	txHash: string,
	explorerUrlBase: string,
	_chainId?: string,
): string {
	return `${explorerUrlBase}/tx/${txHash}`;
}

export function getAddressExplorerUrl(
	address: string,
	explorerUrlBase: string,
	_chainId?: string,
): string {
	return `${explorerUrlBase}/address/${address}`;
}

export function getBlockExplorerUrl(
	blockNumber: number | string,
	explorerUrlBase: string,
	_chainId?: string,
): string {
	return `${explorerUrlBase}/block/${blockNumber}`;
}
