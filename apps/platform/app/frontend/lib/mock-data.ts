import type { ChartPoint, Metrics, UserBalance } from "./types";

export const mockMetrics: Metrics = {
	lastDca: {
		date: "2026-01-08",
		usdAmount: 127.45,
		btcPrice: 98420,
		btcReceived: 0.001295,
	},
	earnedBtc: {
		amount: 0.01523,
		usdValue: 1499.34,
		nextDcaIn: 259200, // 3 days in seconds
	},
	availableToWithdraw: 12450.32,
};

export const mockUserBalance: UserBalance = {
	walletUsdc: 5420.5,
	walletUsdt: 2150.0,
	depositedUsdc: 8000.0,
	depositedUsdt: 4000.0,
	earnedWbtc: 0.00847,
};

// Generate 90 days of mock chart data
export const generateChartData = (days: number): ChartPoint[] => {
	const data: ChartPoint[] = [];
	const now = new Date();
	const btcPrice = 98420;

	for (let i = days - 1; i >= 0; i--) {
		const date = new Date(now);
		date.setDate(date.getDate() - i);
		const dateStr = date.toISOString().split("T")[0];

		const dailyYieldBtc = Math.random() * 0.00006 + 0.00002;

		const isWeeklyDca = i % 7 === 0 && i < days - 1;

		data.push({
			date: dateStr,
			dailyYield: Number(dailyYieldBtc.toFixed(8)),
			btcPurchase: isWeeklyDca
				? {
						usd: Number((dailyYieldBtc * btcPrice * 7).toFixed(2)),
						btc: Number((dailyYieldBtc * 7).toFixed(8)),
					}
				: undefined,
		});
	}

	return data;
};
