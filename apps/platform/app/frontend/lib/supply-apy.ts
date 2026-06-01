/**
 * Supply APY utilities.
 *
 * Fetches supply APY data from partner money market protocols with hourly caching.
 * Currently uses Aave V3 as the underlying protocol.
 *
 * @internal API: https://api.v3.aave.com/graphql
 */

import { z } from "zod";

// Token symbols to match (case-insensitive)
const TOKEN_SYMBOLS = {
	USDC: "USDC",
	USDT: "USDT",
} as const;

const API_URL = "https://api.v3.aave.com/graphql";

// Cache TTL: 1 hour in milliseconds
const CACHE_TTL_MS = 60 * 60 * 1000;

export type SupplyApyData = {
	usdc: number;
	usdt: number;
	average: number;
	lastUpdated: string;
};

// Zod schema for GraphQL response validation
// APY is a PercentValue object with a `value` field (decimal string)
const PercentValueSchema = z.object({
	value: z.string(),
});

const ReserveSupplyInfoSchema = z.object({
	apy: PercentValueSchema,
});

const ReserveSchema = z.object({
	underlyingToken: z.object({
		symbol: z.string(),
	}),
	supplyInfo: ReserveSupplyInfoSchema,
});

const MarketSchema = z.object({
	name: z.string(),
	reserves: z.array(ReserveSchema),
});

const GraphQLResponseSchema = z.object({
	data: z.object({
		markets: z.array(MarketSchema),
	}),
});

// In-memory cache
let cachedData: SupplyApyData | null = null;
let cacheTimestamp: number | null = null;

/**
 * GraphQL query to fetch reserves with APY data from Ethereum mainnet markets.
 */
const MARKETS_QUERY = `
  query GetEthereumMarketsApy {
    markets(request: { chainIds: [1] }) {
      name
      reserves {
        underlyingToken {
          symbol
        }
        supplyInfo {
          apy {
            value
          }
        }
      }
    }
  }
`;

/**
 * Check if the cache is still valid.
 */
function isCacheValid(): boolean {
	if (!cachedData || !cacheTimestamp) return false;
	return Date.now() - cacheTimestamp < CACHE_TTL_MS;
}

/**
 * Parse APY string from API to a number (percentage).
 * API returns APY as a decimal string (e.g., "0.0341" for 3.41%)
 */
function parseApy(apyString: string): number {
	const value = parseFloat(apyString);
	if (Number.isNaN(value)) return 0;
	// Convert decimal to percentage (0.0341 -> 3.41)
	return value * 100;
}

/**
 * Fetch supply APY data from the partner protocol API.
 *
 * @throws Error if the API request fails
 */
async function fetchFromApi(): Promise<SupplyApyData> {
	const response = await fetch(API_URL, {
		method: "POST",
		headers: {
			"Content-Type": "application/json",
		},
		body: JSON.stringify({
			query: MARKETS_QUERY,
		}),
	});

	if (!response.ok) {
		throw new Error(
			`API request failed: ${response.status} ${response.statusText}`,
		);
	}

	const json = await response.json();
	const parsed = GraphQLResponseSchema.parse(json);

	// Find the main Ethereum market
	const mainMarket = parsed.data.markets.find(
		(m) => m.name === "AaveV3Ethereum",
	);

	if (!mainMarket) {
		throw new Error("Ethereum market not found");
	}

	const reserves = mainMarket.reserves;

	// Find USDC and USDT reserves by symbol
	const usdcReserve = reserves.find(
		(r) => r.underlyingToken.symbol === TOKEN_SYMBOLS.USDC,
	);
	const usdtReserve = reserves.find(
		(r) => r.underlyingToken.symbol === TOKEN_SYMBOLS.USDT,
	);

	const usdcApy = usdcReserve ? parseApy(usdcReserve.supplyInfo.apy.value) : 0;
	const usdtApy = usdtReserve ? parseApy(usdtReserve.supplyInfo.apy.value) : 0;

	// Calculate average (only include non-zero values)
	const validApys = [usdcApy, usdtApy].filter((apy) => apy > 0);
	const average =
		validApys.length > 0
			? validApys.reduce((a, b) => a + b, 0) / validApys.length
			: 0;

	return {
		usdc: usdcApy,
		usdt: usdtApy,
		average,
		lastUpdated: new Date().toISOString(),
	};
}

/**
 * Get supply APY data with hourly caching.
 *
 * Returns cached data if available and not expired, otherwise fetches fresh data.
 *
 * @example
 * ```ts
 * const apy = await getSupplyApy()
 * console.log(`USDC APY: ${apy.usdc}%`)
 * console.log(`USDT APY: ${apy.usdt}%`)
 * console.log(`Average APY: ${apy.average}%`)
 * ```
 */
export async function getSupplyApy(): Promise<SupplyApyData> {
	if (isCacheValid() && cachedData) {
		return cachedData;
	}

	const data = await fetchFromApi();

	// Update cache
	cachedData = data;
	cacheTimestamp = Date.now();

	return data;
}

/**
 * Get only the USDC supply APY.
 */
export async function getUsdcApy(): Promise<number> {
	const data = await getSupplyApy();
	return data.usdc;
}

/**
 * Get only the USDT supply APY.
 */
export async function getUsdtApy(): Promise<number> {
	const data = await getSupplyApy();
	return data.usdt;
}

/**
 * Get the average supply APY between USDC and USDT.
 */
export async function getAverageApy(): Promise<number> {
	const data = await getSupplyApy();
	return data.average;
}

/**
 * Force refresh the APY cache.
 *
 * Useful when you need to ensure fresh data regardless of cache status.
 */
export async function refreshSupplyApy(): Promise<SupplyApyData> {
	cachedData = null;
	cacheTimestamp = null;
	return getSupplyApy();
}

/**
 * Clear the APY cache without fetching new data.
 */
export function clearSupplyApyCache(): void {
	cachedData = null;
	cacheTimestamp = null;
}

/**
 * Get cache status information.
 */
export function getApyCacheStatus(): {
	isCached: boolean;
	expiresAt: string | null;
	remainingMs: number | null;
} {
	if (!cacheTimestamp || !cachedData) {
		return { isCached: false, expiresAt: null, remainingMs: null };
	}

	const expiresAtMs = cacheTimestamp + CACHE_TTL_MS;
	const remainingMs = Math.max(0, expiresAtMs - Date.now());

	return {
		isCached: remainingMs > 0,
		expiresAt: new Date(expiresAtMs).toISOString(),
		remainingMs: remainingMs > 0 ? remainingMs : null,
	};
}

/**
 * Format APY value as a percentage string.
 *
 * @param apy - APY value as a number (e.g., 3.41)
 * @param decimals - Number of decimal places (default: 2)
 * @returns Formatted string (e.g., "3.41%")
 */
export function formatApy(apy: number, decimals = 2): string {
	return `${apy.toFixed(decimals)}%`;
}
