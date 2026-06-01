/**
 * Live exchange rates to USD for supported tokens.
 *
 * Rates are fetched server-side from Alchemy Prices API and shared
 * via Inertia shared props. Falls back to static values if the API
 * is unavailable.
 */

import { usePage } from "@inertiajs/react";
import { useCallback, useMemo } from "react";

export type TokenSymbol = "USDC" | "USDT" | "wBTC";

/**
 * Shape of the exchange_rates Inertia shared prop.
 */
type ExchangeRatesProps = Record<TokenSymbol, number | null> | null;

/**
 * Fallback rates used when the live API data is unavailable.
 */
const FALLBACK_RATES: Record<TokenSymbol, number> = {
	USDC: 1.0,
	USDT: 1.0,
	wBTC: 100_000,
};

/**
 * Stablecoin 1:1 rates, used for "par" USD calculations.
 */
const PAR_RATES: Partial<Record<TokenSymbol, number>> = {
	USDC: 1.0,
	USDT: 1.0,
};

/**
 * Hook to access live exchange rates from Inertia shared data.
 * Falls back to static rates if the API is unavailable.
 *
 * @returns Object with rate helpers and live status
 *
 * @example
 * ```tsx
 * const { toUsd, getRate, isLive } = useExchangeRates()
 * const usdValue = toUsd(100, 'USDC') // 100.00
 * const btcRate = getRate('wBTC')      // ~105000
 * ```
 */
export function useExchangeRates() {
	const { exchange_rates } = usePage<{ exchange_rates?: ExchangeRatesProps }>()
		.props;

	// Build a stable rates object so memoized callbacks only change when
	// the underlying exchange_rates prop actually changes.
	const rates = useMemo<Record<TokenSymbol, number>>(
		() => ({
			USDC: exchange_rates?.USDC ?? FALLBACK_RATES.USDC,
			USDT: exchange_rates?.USDT ?? FALLBACK_RATES.USDT,
			wBTC: exchange_rates?.wBTC ?? FALLBACK_RATES.wBTC,
		}),
		[exchange_rates?.USDC, exchange_rates?.USDT, exchange_rates?.wBTC],
	);

	/**
	 * Get the USD rate for a token, falling back to a static rate.
	 */
	const getRate = useCallback(
		(symbol: TokenSymbol): number => rates[symbol],
		[rates],
	);

	/**
	 * Convert a token amount to its USD value.
	 */
	const toUsd = useCallback(
		(amount: number, symbol: TokenSymbol): number => amount * rates[symbol],
		[rates],
	);

	/**
	 * Convert a token amount to USD using 1:1 rates for stables.
	 */
	const toUsdAtPar = useCallback(
		(amount: number, symbol: TokenSymbol): number =>
			amount * (PAR_RATES[symbol] ?? rates[symbol]),
		[rates],
	);

	/**
	 * Convert a USD value to a token amount.
	 */
	const fromUsd = useCallback(
		(usdAmount: number, symbol: TokenSymbol): number =>
			usdAmount / rates[symbol],
		[rates],
	);

	/**
	 * Format a token amount as a USD string (e.g. "$1,234.56").
	 */
	const formatAsUsd = useCallback(
		(
			amount: number,
			symbol: TokenSymbol,
			options: Intl.NumberFormatOptions = {},
		): string => {
			const usdValue = amount * rates[symbol];
			return new Intl.NumberFormat("en-US", {
				style: "currency",
				currency: "USD",
				minimumFractionDigits: 2,
				maximumFractionDigits: 2,
				...options,
			}).format(usdValue);
		},
		[rates],
	);

	return {
		getRate,
		toUsd,
		toUsdAtPar,
		fromUsd,
		formatAsUsd,
		isLive: exchange_rates != null,
	};
}

/**
 * List of all supported token symbols.
 */
export const SUPPORTED_TOKENS: TokenSymbol[] = ["USDC", "USDT", "wBTC"];
