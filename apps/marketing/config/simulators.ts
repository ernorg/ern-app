/**
 * Simulator Configuration
 *
 * Central configuration for all simulator components.
 * Edit these values to adjust simulator behavior across the site.
 *
 * ============================================================
 * YIELD SIMULATOR
 * ============================================================
 */
export const YIELD_SIMULATOR = {
	/** Maximum deposit amount allowed */
	maxDeposit: 1_000_000_000,

	/** Default deposit amount shown on load */
	defaultDeposit: 10_000,

	/** Base deposit amount for reference data calculations */
	baseDeposit: 10_000,

	/** Debounce delay for input changes (ms) */
	debounceDelay: 200,

	/** Default benchmark to compare against */
	defaultBenchmark: "defiMoneyMarkets" as const,

	/** Default time horizon */
	defaultTimeHorizon: "2021-2026" as const,
};

/**
 * ============================================================
 * TIME HORIZONS
 * ============================================================
 */
export const TIME_HORIZONS = {
	"2021-2026": {
		id: "2021-2026",
		label: "5 years",
		description: "5-year performance",
		startYear: 2021,
		years: 5,
	},
	"2016-2026": {
		id: "2016-2026",
		label: "10 years",
		description: "10-year performance",
		startYear: 2016,
		years: 10,
	},
} as const;

export type TimeHorizonId = keyof typeof TIME_HORIZONS;
export type TimeHorizon = (typeof TIME_HORIZONS)[TimeHorizonId];

/**
 * ============================================================
 * HISTORICAL PERFORMANCE DATA
 * ============================================================
 *
 * ERN Protocol Historical Performance based on $10,000 deposit.
 * Strategy: Principal Protected Long Term Bitcoin DCA
 * - Deposit once, accumulate BTC weekly via yield, hold long term
 * - Bitcoin Exit Price: $88,000 (January 2026 average)
 * End date: Jan 31, 2026
 */
export type HistoricalEntry = {
	entryDate: string;
	entryYear: number;
	ernTotalReturn: number;
	annualized: number;
	btcAccumulated: number;
	defiMoneyMarkets: number;
	tBills: number;
	bankDeposits: number;
};

export const HISTORICAL_PERFORMANCE = {
	baseDeposit: 10_000,
	endDate: "Jan 31, 2026",
	btcExitPrice: 88_000,
	strategy: "Principal Protected Long Term Bitcoin DCA",
	entries: [
		// 10-Year horizon entries (2016-2026)
		// Constant 5.5% APY, $550/year yield, BTC accumulated at yearly avg prices
		{
			entryDate: "Jan 2016",
			entryYear: 2016,
			ernTotalReturn: 1114.75,
			annualized: 28.27,
			btcAccumulated: 1.3804,
			defiMoneyMarkets: 55.0,
			tBills: 28.12,
			bankDeposits: 6.43,
		},
		{
			entryDate: "Jan 2017",
			entryYear: 2017,
			ernTotalReturn: 363.25,
			annualized: 18.55,
			btcAccumulated: 0.4121,
			defiMoneyMarkets: 49.5,
			tBills: 27.8,
			bankDeposits: 6.37,
		},
		{
			entryDate: "Jan 2018",
			entryYear: 2018,
			ernTotalReturn: 241.12,
			annualized: 16.57,
			btcAccumulated: 0.274,
			defiMoneyMarkets: 44.0,
			tBills: 26.85,
			bankDeposits: 6.31,
		},
		{
			entryDate: "Jan 2019",
			entryYear: 2019,
			ernTotalReturn: 166.54,
			annualized: 15.15,
			btcAccumulated: 0.1894,
			defiMoneyMarkets: 38.5,
			tBills: 24.89,
			bankDeposits: 6.23,
		},
		{
			entryDate: "Jan 2020",
			entryYear: 2020,
			ernTotalReturn: 101.2,
			annualized: 12.47,
			btcAccumulated: 0.1151,
			defiMoneyMarkets: 33.0,
			tBills: 22.81,
			bankDeposits: 6.13,
		},
		// 5-Year horizon entries (2021-2026)
		// Historical Aave APYs: 2021: 6.85%, 2022: 2.27%, 2023: 3.45%, 2024: 6.55%, 2025: 5.93%
		{
			entryDate: "Jan 2021",
			entryYear: 2021,
			ernTotalReturn: 46.02,
			annualized: 7.86,
			btcAccumulated: 0.0523,
			defiMoneyMarkets: 25.05,
			tBills: 10.95,
			bankDeposits: 3.35,
		},
		{
			entryDate: "Jan 2022",
			entryYear: 2022,
			ernTotalReturn: 32.21,
			annualized: 7.24,
			btcAccumulated: 0.0366,
			defiMoneyMarkets: 18.2,
			tBills: 10.91,
			bankDeposits: 3.29,
		},
		{
			entryDate: "Jan 2023",
			entryYear: 2023,
			ernTotalReturn: 28.25,
			annualized: 8.64,
			btcAccumulated: 0.0321,
			defiMoneyMarkets: 15.93,
			tBills: 8.78,
			bankDeposits: 2.79,
		},
		{
			entryDate: "Jan 2024",
			entryYear: 2024,
			ernTotalReturn: 14.87,
			annualized: 7.18,
			btcAccumulated: 0.0169,
			defiMoneyMarkets: 12.48,
			tBills: 3.49,
			bankDeposits: 0.29,
		},
		{
			entryDate: "Jan 2025",
			entryYear: 2025,
			ernTotalReturn: 5.46,
			annualized: 5.46,
			btcAccumulated: 0.0062,
			defiMoneyMarkets: 5.93,
			tBills: 4.1,
			bankDeposits: 3.5,
		},
	] as HistoricalEntry[],
};

/**
 * ============================================================
 * CUMULATIVE GROWTH DATA
 * ============================================================
 *
 * Year-by-year portfolio values for $10,000 deposit.
 * Used for cumulative growth chart visualization.
 * Based on weekly DCA from Aave yield into BTC.
 */
export type CumulativeDataPoint = {
	year: number;
	label: string;
	ernValue: number;
	defiMoneyMarkets: number;
	tBills: number;
	bankDeposits: number;
};

// Cumulative growth starting from Jan 2016 ($10,000 deposit) - 10 Year
// ERN values based on BTC DCA at yearly average prices, valued at $88k exit
export const CUMULATIVE_GROWTH_2016: CumulativeDataPoint[] = [
	{
		year: 2016,
		label: "2016",
		ernValue: 10000,
		defiMoneyMarkets: 10000,
		tBills: 10000,
		bankDeposits: 10000,
	},
	{
		year: 2017,
		label: "2017",
		ernValue: 95214, // 0.9683 BTC * $88k + principal
		defiMoneyMarkets: 10550,
		tBills: 10032,
		bankDeposits: 10006,
	},
	{
		year: 2018,
		label: "2018",
		ernValue: 107367, // cumulative BTC value
		defiMoneyMarkets: 11130,
		tBills: 10127,
		bankDeposits: 10012,
	},
	{
		year: 2019,
		label: "2019",
		ernValue: 114813,
		defiMoneyMarkets: 11742,
		tBills: 10325,
		bankDeposits: 10020,
	},
	{
		year: 2020,
		label: "2020",
		ernValue: 121352,
		defiMoneyMarkets: 12388,
		tBills: 10540,
		bankDeposits: 10030,
	},
	{
		year: 2021,
		label: "2021",
		ernValue: 125796,
		defiMoneyMarkets: 13070,
		tBills: 10579,
		bankDeposits: 10036,
	},
	{
		year: 2022,
		label: "2022",
		ernValue: 126905,
		defiMoneyMarkets: 13965,
		tBills: 10583,
		bankDeposits: 10042,
	},
	{
		year: 2023,
		label: "2023",
		ernValue: 128454,
		defiMoneyMarkets: 14447,
		tBills: 10808,
		bankDeposits: 10092,
	},
	{
		year: 2024,
		label: "2024",
		ernValue: 130187,
		defiMoneyMarkets: 15211,
		tBills: 11379,
		bankDeposits: 10344,
	},
	{
		year: 2026,
		label: "Jan '26",
		ernValue: 121475, // Final: 1.3804 BTC * $88k
		defiMoneyMarkets: 15500,
		tBills: 12812,
		bankDeposits: 10643,
	},
];

// Cumulative growth starting from Jan 2021 ($10,000 deposit) - 5 Year
export const CUMULATIVE_GROWTH_2021: CumulativeDataPoint[] = [
	{
		year: 2021,
		label: "2021",
		ernValue: 10000,
		defiMoneyMarkets: 10000,
		tBills: 10000,
		bankDeposits: 10000,
	},
	{
		year: 2022,
		label: "2022",
		ernValue: 11382, // BTC accumulated from 2021 yield
		defiMoneyMarkets: 10685,
		tBills: 10004,
		bankDeposits: 10006,
	},
	{
		year: 2023,
		label: "2023",
		ernValue: 12024,
		defiMoneyMarkets: 10912,
		tBills: 10217,
		bankDeposits: 10056,
	},
	{
		year: 2024,
		label: "2024",
		ernValue: 13115,
		defiMoneyMarkets: 11289,
		tBills: 10756,
		bankDeposits: 10306,
	},
	{
		year: 2026,
		label: "Jan '26",
		ernValue: 14602, // Final: 0.0523 BTC * $88k + principal
		defiMoneyMarkets: 12505,
		tBills: 11095,
		bankDeposits: 10335,
	},
];

/**
 * Get cumulative growth data for a time horizon
 */
export function getCumulativeGrowthData(
	horizonId: TimeHorizonId,
): CumulativeDataPoint[] {
	return horizonId === "2016-2026"
		? CUMULATIVE_GROWTH_2016
		: CUMULATIVE_GROWTH_2021;
}

/**
 * Get historical entry by time horizon
 */
export function getHistoricalEntryByHorizon(
	horizonId: TimeHorizonId,
): HistoricalEntry | undefined {
	const horizon = TIME_HORIZONS[horizonId];
	return HISTORICAL_PERFORMANCE.entries.find(
		(entry) => entry.entryYear === horizon.startYear,
	);
}

/**
 * Get entries filtered by time horizon (all entries from start year onwards)
 */
export function getEntriesForHorizon(
	horizonId: TimeHorizonId,
): HistoricalEntry[] {
	const horizon = TIME_HORIZONS[horizonId];
	return HISTORICAL_PERFORMANCE.entries.filter(
		(entry) => entry.entryYear >= horizon.startYear,
	);
}

/**
 * ============================================================
 * SHARE TO EARN SIMULATOR
 * ============================================================
 */
export const SHARE_TO_EARN_SIMULATOR = {
	/** Referral commission rate (as decimal, e.g., 0.10 = 10%) */
	referralRate: 0.1,

	/** Maximum number of referrals to simulate */
	maxReferrals: 1000,

	/** Default number of referrals */
	defaultReferrals: 10,

	/** Default average deposit per referral */
	defaultAvgDeposit: 5_000,

	/** Maximum average deposit per referral */
	maxAvgDeposit: 1_000_000,

	/** Average APY for earnings calculation (as decimal) */
	avgApy: 0.05,

	/** Debounce delay for input changes (ms) */
	debounceDelay: 200,
};

/**
 * ============================================================
 * BENCHMARK CONFIGURATIONS
 * ============================================================
 *
 * Benchmark options for yield comparison.
 * Returns are derived from historical data (daily rate calculations).
 */
export const BENCHMARKS = {
	bankDeposits: {
		id: "bankDeposits",
		label: "Banks",
		description: "Money Market Funds & savings",
		dataKey: "bankDeposits" as const,
	},
	tBills: {
		id: "tBills",
		label: "Treasuries",
		description: "US Treasury Bills",
		dataKey: "tBills" as const,
	},
	defiMoneyMarkets: {
		id: "defiMoneyMarkets",
		label: "Aave",
		description: "Aave, Compound & similar protocols",
		dataKey: "defiMoneyMarkets" as const,
	},
} as const;

/**
 * ============================================================
 * BENCHMARK YIELD RATES
 * ============================================================
 *
 * Annualized yield rates for each benchmark per time horizon.
 * Derived from historical performance data.
 */
export const BENCHMARK_YIELD_RATES = {
	"2016-2026": {
		bankDeposits: { label: "Banks", rate: "0.63%", currency: "USD" },
		tBills: { label: "Treasuries", rate: "2.51%", currency: "USD" },
		defiMoneyMarkets: { label: "Aave", rate: "5.5%", currency: "USD" },
		ern: { label: "Ern", rate: "28.27%", currency: "BTC" },
	},
	"2021-2026": {
		bankDeposits: { label: "Banks", rate: "0.66%", currency: "USD" },
		tBills: { label: "Treasuries", rate: "2.10%", currency: "USD" },
		defiMoneyMarkets: { label: "Aave", rate: "5.5%", currency: "USD" },
		ern: { label: "Ern", rate: "5%", currency: "BTC" },
	},
} as const;

export type BenchmarkYieldRates = typeof BENCHMARK_YIELD_RATES;
export type BenchmarkYieldRateEntry = BenchmarkYieldRates[TimeHorizonId];

/**
 * Get benchmark yield rates for a time horizon
 */
export function getBenchmarkYieldRates(
	horizonId: TimeHorizonId,
): BenchmarkYieldRateEntry {
	return BENCHMARK_YIELD_RATES[horizonId];
}

export type BenchmarkId = keyof typeof BENCHMARKS;
export type Benchmark = (typeof BENCHMARKS)[BenchmarkId];
export type BenchmarkDataKey = Benchmark["dataKey"];

/**
 * Get benchmark by ID with fallback to default
 */
export function getBenchmark(id: BenchmarkId): Benchmark {
	return BENCHMARKS[id] ?? BENCHMARKS[YIELD_SIMULATOR.defaultBenchmark];
}

/**
 * Get all benchmarks as an array for iteration
 */
export function getAllBenchmarks(): Benchmark[] {
	return Object.values(BENCHMARKS);
}

/**
 * Get benchmark return from historical entry
 */
export function getBenchmarkReturn(
	entry: HistoricalEntry,
	benchmarkId: BenchmarkId,
): number {
	const benchmark = getBenchmark(benchmarkId);
	return entry[benchmark.dataKey];
}
