import { Head, router, usePage } from "@inertiajs/react";
import {
	ArrowSquareOut,
	ArrowsDownUp,
	CurrencyBtc,
	FileText,
	Pulse,
	TrendUp,
	Users,
	Wallet,
} from "@phosphor-icons/react";
import type { ReactNode } from "react";
import {
	Area,
	AreaChart,
	Bar,
	CartesianGrid,
	Cell,
	ComposedChart,
	Legend,
	Line,
	LineChart,
	ReferenceLine,
	ResponsiveContainer,
	Tooltip,
	XAxis,
	YAxis,
} from "recharts";
import { Button, Card, CardContent, CardHeader, CardTitle } from "ui";
import AdminLayout from "@/layouts/admin-layout";
import { getAddressExplorerUrl } from "@/lib/explorer-urls";

interface Stats {
	total_wallets: number;
	wallets_with_deposits: number;
	total_referrals: number;
	locked_referrals: number;
	total_events: number;
	processed_events: number;
	unprocessed_events: number;
}

interface ContractStats {
	id: number;
	name: string;
	address: string;
	underlying_asset: string;
	total_assets: string | null;
	last_harvest_at: string | null;
}

interface FirstConnectedTimelinePoint {
	date: string;
	label: string;
	count: number;
}

interface DepositWithdrawalVolumePoint {
	date: string;
	label: string;
	deposits: string;
	withdrawals: string;
	[contractName: string]: string;
}

interface WbtcRewardsPoint {
	date: string;
	label: string;
	daily: string;
	cumulative: string;
}

interface HarvestFeesPoint {
	date: string;
	label: string;
	daily: string;
	cumulative: string;
}

interface ActiveDepositorsPoint {
	date: string;
	label: string;
	count: number;
}

interface PageProps {
	total_assets: string | null;
	contracts: ContractStats[];
	last_harvest_at: string | null;
	stats: Stats;
	aggregation: "day" | "month";
	first_connected_wallets_timeline: FirstConnectedTimelinePoint[];
	deposit_withdrawal_volume: DepositWithdrawalVolumePoint[];
	contract_names: string[];
	wbtc_rewards_timeline: WbtcRewardsPoint[];
	active_depositors_timeline: ActiveDepositorsPoint[];
	harvest_fees_timeline: HarvestFeesPoint[];
	explorer_url_base: string;
	chain_id: string;
	[key: string]: unknown;
}

const CHART_COLORS = {
	green: "#22c55e",
	red: "#ef4444",
	indigo: "#6366f1",
	amber: "#f59e0b",
	emerald: "#10b981",
	violet: "#8b5cf6",
	cyan: "#06b6d4",
	pink: "#ec4899",
	orange: "#ea580c",
	purple: "#7c3aed",
} as const;

function formatAmount(amount: string | null | undefined, decimals = 6): string {
	if (!amount) return "-";
	const num = BigInt(amount);
	const formatted = Number(num) / 10 ** decimals;
	return formatted.toLocaleString(undefined, { maximumFractionDigits: 2 });
}

function formatAddress(address: string | null | undefined): string {
	if (!address) return "-";
	return `${address.slice(0, 6)}...${address.slice(-4)}`;
}

function formatDate(dateString: string | null | undefined): string {
	if (!dateString) return "Never";
	const date = new Date(dateString);
	if (Number.isNaN(date.getTime())) return "Invalid Date";
	return date.toLocaleString(undefined, {
		year: "numeric",
		month: "short",
		day: "numeric",
		hour: "2-digit",
		minute: "2-digit",
	});
}

// Format raw amount to human-readable (converts from raw token amount with decimals)
function formatChartAmount(
	amount: string | undefined,
	decimals: number = 6,
): number {
	if (!amount) return 0;
	return Number(BigInt(amount)) / 10 ** decimals;
}

// Custom tooltip for the deposit/withdrawal chart
function VolumeTooltip({
	active,
	payload,
	label,
}: {
	active?: boolean;
	payload?: Array<{
		payload: {
			deposits: number;
			withdrawals: number;
			netFlow: number;
			volume: number;
		};
	}>;
	label?: string;
}) {
	if (active && payload && payload.length) {
		const point = payload[0].payload;
		const fmt = (v: number) =>
			`$${Math.abs(v).toLocaleString(undefined, { maximumFractionDigits: 2 })}`;
		return (
			<div className="bg-background border rounded-lg p-3 shadow-lg">
				<p className="font-medium mb-2">{label}</p>
				<p className="text-sm" style={{ color: CHART_COLORS.green }}>
					Deposits: {fmt(point.deposits)}
				</p>
				<p className="text-sm" style={{ color: CHART_COLORS.red }}>
					Withdrawals: {fmt(point.withdrawals)}
				</p>
				<p
					className="text-sm"
					style={{
						color: point.netFlow >= 0 ? CHART_COLORS.green : CHART_COLORS.red,
					}}
				>
					Net Flow: {point.netFlow < 0 ? "-" : ""}
					{fmt(point.netFlow)}
				</p>
				<p className="text-sm" style={{ color: CHART_COLORS.indigo }}>
					Volume: {fmt(point.volume)}
				</p>
			</div>
		);
	}
	return null;
}

// Custom tooltip for the TVL chart
function TvlTooltip({
	active,
	payload,
	label,
	keyLabels,
}: {
	active?: boolean;
	payload?: Array<{ value: number; dataKey: string; color: string }>;
	label?: string;
	keyLabels?: Record<string, string>;
}) {
	if (active && payload && payload.length) {
		return (
			<div className="bg-background border rounded-lg p-3 shadow-lg">
				<p className="font-medium mb-2">{label}</p>
				{payload.map((entry) => {
					const displayName =
						entry.dataKey === "tvl"
							? "Total TVL"
							: (keyLabels?.[entry.dataKey] ?? entry.dataKey);
					return (
						<p
							key={entry.dataKey}
							className="text-sm"
							style={{ color: entry.color }}
						>
							{displayName}: $
							{entry.value.toLocaleString(undefined, {
								maximumFractionDigits: 2,
							})}
						</p>
					);
				})}
			</div>
		);
	}
	return null;
}

// Format raw wBTC amount (8 decimals) to human-readable number
function formatBtcAmount(amount: string | undefined): number {
	if (!amount) return 0;
	return Number(BigInt(amount)) / 10 ** 8;
}

function formatSatsFromBtcRawAmount(amount: string | undefined): number {
	if (!amount) return 0;
	return Number(BigInt(amount));
}

// Custom tooltip for the wBTC rewards chart
function WbtcRewardsTooltip({
	active,
	payload,
	label,
}: {
	active?: boolean;
	payload?: Array<{ value: number; dataKey: string; color: string }>;
	label?: string;
}) {
	if (active && payload && payload.length) {
		return (
			<div className="bg-background border rounded-lg p-3 shadow-lg">
				<p className="font-medium mb-2">{label}</p>
				{payload.map((entry) => (
					<p
						key={entry.dataKey}
						style={{ color: entry.color }}
						className="text-sm"
					>
						{entry.dataKey === "daily" ? "Daily" : "Cumulative"}:{" "}
						{entry.value.toLocaleString(undefined, {
							minimumFractionDigits: 4,
							maximumFractionDigits: 8,
						})}{" "}
						BTC
					</p>
				))}
			</div>
		);
	}
	return null;
}

// Custom tooltip for the active depositors chart
function ActiveDepositorsTooltip({
	active,
	payload,
	label,
}: {
	active?: boolean;
	payload?: Array<{ value: number }>;
	label?: string;
}) {
	if (active && payload && payload.length) {
		return (
			<div className="bg-background border rounded-lg p-3 shadow-lg">
				<p className="font-medium mb-2">{label}</p>
				<p className="text-sm" style={{ color: CHART_COLORS.emerald }}>
					Active Depositors: {payload[0].value.toLocaleString()}
				</p>
			</div>
		);
	}
	return null;
}

// Custom tooltip for the harvest fees chart
function HarvestFeesTooltip({
	active,
	payload,
	label,
}: {
	active?: boolean;
	payload?: Array<{ value: number; dataKey: string; color: string }>;
	label?: string;
}) {
	if (active && payload && payload.length) {
		return (
			<div className="bg-background border rounded-lg p-3 shadow-lg">
				<p className="font-medium mb-2">{label}</p>
				{payload.map((entry) => (
					<p
						key={entry.dataKey}
						style={{ color: entry.color }}
						className="text-xs font-mono"
					>
						{entry.dataKey === "daily" ? "Daily" : "Cumulative"}:{" "}
						{entry.value.toLocaleString(undefined, {
							maximumFractionDigits: 0,
						})}{" "}
						sats
					</p>
				))}
			</div>
		);
	}
	return null;
}

function AdminStats() {
	const {
		contracts,
		stats,
		aggregation,
		first_connected_wallets_timeline,
		deposit_withdrawal_volume,
		contract_names,
		wbtc_rewards_timeline,
		active_depositors_timeline,
		harvest_fees_timeline,
		explorer_url_base,
		chain_id,
	} = usePage<PageProps>().props;

	// Transform deposit/withdrawal volume for the chart
	const volumeChartData = deposit_withdrawal_volume.map((point) => {
		const deposits = formatChartAmount(point.deposits, 6);
		const withdrawals = formatChartAmount(point.withdrawals, 6);
		return {
			date: point.date,
			label: point.label,
			deposits,
			withdrawals,
			netFlow: deposits - withdrawals,
			volume: deposits + withdrawals,
		};
	});

	// Build a mapping from contract name -> safe key (address) and safe key -> display label
	// Using contract address as the safe key avoids dots/special chars in Recharts dataKey
	const contractSafeKeys = new Map<string, string>();
	const safeKeyLabels: Record<string, string> = {};
	for (const contract of contracts) {
		contractSafeKeys.set(contract.name, contract.address);
		safeKeyLabels[contract.address] = contract.name;
	}

	// Compute cumulative net deposits (TVL over time) with per-contract breakdowns
	const tvlChartData = (() => {
		let cumulative = 0;
		const contractCumulatives: Record<string, number> = {};
		for (const name of contract_names) {
			const safeKey = contractSafeKeys.get(name) ?? name;
			contractCumulatives[safeKey] = 0;
		}

		return deposit_withdrawal_volume.map((point) => {
			const deposits = formatChartAmount(point.deposits, 6);
			const withdrawals = formatChartAmount(point.withdrawals, 6);
			cumulative += deposits - withdrawals;

			const entry: Record<string, unknown> = {
				date: point.date,
				label: point.label,
				tvl: Math.round(cumulative * 100) / 100,
			};

			// Add per-contract cumulative TVL keyed by safe key (address)
			for (const name of contract_names) {
				const safeKey = contractSafeKeys.get(name) ?? name;
				const netDeposit = formatChartAmount(point[name], 6);
				contractCumulatives[safeKey] += netDeposit;
				entry[safeKey] = Math.round(contractCumulatives[safeKey] * 100) / 100;
			}

			return entry;
		});
	})();

	// Transform wBTC rewards data for the chart
	const wbtcRewardsChartData = wbtc_rewards_timeline.map((point) => ({
		date: point.date,
		label: point.label,
		daily: formatBtcAmount(point.daily),
		cumulative: formatBtcAmount(point.cumulative),
	}));

	// Transform harvest fees data for the chart (raw fee amounts use BTC 8-decimals, so raw units are sats)
	const harvestFeesChartData = harvest_fees_timeline.map((point) => ({
		date: point.date,
		label: point.label,
		daily: formatSatsFromBtcRawAmount(point.daily),
		cumulative: formatSatsFromBtcRawAmount(point.cumulative),
	}));

	function setAggregation(value: "day" | "month") {
		router.get(
			window.location.pathname,
			{ aggregation: value },
			{ preserveState: true, preserveScroll: true },
		);
	}

	return (
		<>
			<Head title="Admin - Stats" />

			<div className="space-y-6">
				{/* Contract Stats */}
				{contracts.length > 0 && (
					<div className="grid gap-4 md:grid-cols-2">
						{contracts.map((contract) => (
							<Card key={contract.id}>
								<CardHeader className="flex flex-row items-center justify-between space-y-0 pb-2">
									<div className="flex items-center gap-2">
										<CardTitle className="text-sm font-medium">
											{contract.name}
										</CardTitle>
										<span className="text-xs bg-muted px-1.5 py-0.5 rounded">
											{contract.underlying_asset}
										</span>
									</div>
									<a
										href={getAddressExplorerUrl(
											contract.address,
											explorer_url_base,
											chain_id,
										)}
										target="_blank"
										rel="noopener noreferrer"
										className="text-primary hover:underline"
										aria-label={`Open ${contract.name} contract in explorer`}
									>
										<ArrowSquareOut className="size-4" />
									</a>
								</CardHeader>
								<CardContent className="space-y-3">
									<div className="flex justify-between items-center">
										<span className="text-sm text-muted-foreground">TVL</span>
										<span className="text-lg font-semibold">
											${formatAmount(contract.total_assets)}
										</span>
									</div>
									<div className="flex justify-between items-center">
										<span className="text-sm text-muted-foreground">
											Last Harvest
										</span>
										<span className="text-sm">
											{formatDate(contract.last_harvest_at)}
										</span>
									</div>
									<div className="flex justify-between items-center">
										<span className="text-sm text-muted-foreground">
											Contract
										</span>
										<span className="text-sm font-mono">
											{formatAddress(contract.address)}
										</span>
									</div>
								</CardContent>
							</Card>
						))}
					</div>
				)}

				{/* Platform Stats */}
				<div className="grid gap-4 md:grid-cols-2 lg:grid-cols-4">
					<Card>
						<CardHeader className="flex flex-row items-center justify-between space-y-0 pb-2">
							<CardTitle className="text-sm font-medium">
								Total Wallets
							</CardTitle>
							<Wallet className="size-4 text-muted-foreground" />
						</CardHeader>
						<CardContent>
							<div className="text-2xl font-bold">
								{stats.total_wallets.toLocaleString()}
							</div>
							<p className="text-xs text-muted-foreground">
								{stats.wallets_with_deposits} with deposits
							</p>
						</CardContent>
					</Card>

					<Card>
						<CardHeader className="flex flex-row items-center justify-between space-y-0 pb-2">
							<CardTitle className="text-sm font-medium">
								Total Referrals
							</CardTitle>
							<Users className="size-4 text-muted-foreground" />
						</CardHeader>
						<CardContent>
							<div className="text-2xl font-bold">
								{stats.total_referrals.toLocaleString()}
							</div>
							<p className="text-xs text-muted-foreground">
								{stats.locked_referrals} locked
							</p>
						</CardContent>
					</Card>

					<Card>
						<CardHeader className="flex flex-row items-center justify-between space-y-0 pb-2">
							<CardTitle className="text-sm font-medium">
								Contract Events
							</CardTitle>
							<Pulse className="size-4 text-muted-foreground" />
						</CardHeader>
						<CardContent>
							<div className="text-2xl font-bold">
								{stats.total_events.toLocaleString()}
							</div>
							<p className="text-xs text-muted-foreground">
								{stats.processed_events} processed
							</p>
						</CardContent>
					</Card>

					<Card>
						<CardHeader className="flex flex-row items-center justify-between space-y-0 pb-2">
							<CardTitle className="text-sm font-medium">
								Pending Events
							</CardTitle>
							<FileText className="size-4 text-muted-foreground" />
						</CardHeader>
						<CardContent>
							<div className="text-2xl font-bold">
								{stats.unprocessed_events.toLocaleString()}
							</div>
							<p className="text-xs text-muted-foreground">
								Awaiting processing
							</p>
						</CardContent>
					</Card>
				</div>

				{/* Aggregation Picker */}
				<div className="flex items-center justify-end gap-2">
					<span className="text-sm text-muted-foreground">Aggregation:</span>
					<Button
						type="button"
						size="sm"
						variant={aggregation === "day" ? "solid" : "soft"}
						colorScheme={aggregation === "day" ? "primary" : "secondary"}
						onClick={() => setAggregation("day")}
						data-admin-allowed
					>
						Daily
					</Button>
					<Button
						type="button"
						size="sm"
						variant={aggregation === "month" ? "solid" : "soft"}
						colorScheme={aggregation === "month" ? "primary" : "secondary"}
						onClick={() => setAggregation("month")}
						data-admin-allowed
					>
						Monthly
					</Button>
				</div>

				{/* Deposit & Withdrawal Volume + TVL Over Time */}
				{volumeChartData.length > 0 && (
					<div className="grid gap-4 md:grid-cols-2">
						<Card>
							<CardHeader className="flex flex-row items-center justify-between space-y-0 pb-2">
								<CardTitle className="text-sm font-medium">
									Deposit & Withdrawal Volume
								</CardTitle>
								<ArrowsDownUp className="size-4 text-muted-foreground" />
							</CardHeader>
							<CardContent>
								<div className="h-[350px] w-full">
									<ResponsiveContainer width="100%" height="100%">
										<ComposedChart
											data={volumeChartData}
											margin={{ top: 5, right: 20, left: 10, bottom: 5 }}
										>
											<CartesianGrid
												strokeDasharray="3 3"
												className="stroke-muted"
											/>
											<XAxis
												dataKey="label"
												className="text-xs"
												tick={{ fill: "hsl(var(--muted-foreground))" }}
											/>
											<YAxis
												className="text-xs"
												tick={{ fill: "hsl(var(--muted-foreground))" }}
												tickFormatter={(value) =>
													`${value < 0 ? "-" : ""}$${Math.abs(value).toLocaleString()}`
												}
											/>
											<Tooltip content={<VolumeTooltip />} />
											<ReferenceLine
												y={0}
												stroke="hsl(var(--muted-foreground))"
												strokeWidth={1}
											/>
											<Bar
												dataKey="netFlow"
												name="Net Flow"
												radius={[4, 4, 4, 4]}
											>
												{volumeChartData.map((entry) => (
													<Cell
														key={entry.date}
														fill={
															entry.netFlow >= 0
																? CHART_COLORS.green
																: CHART_COLORS.red
														}
													/>
												))}
											</Bar>
											<Line
												type="monotone"
												dataKey="volume"
												name="Volume"
												stroke={CHART_COLORS.indigo}
												strokeWidth={2}
												dot={false}
											/>
										</ComposedChart>
									</ResponsiveContainer>
								</div>
							</CardContent>
						</Card>

						<Card>
							<CardHeader className="flex flex-row items-center justify-between space-y-0 pb-2">
								<CardTitle className="text-sm font-medium">
									TVL Over Time
								</CardTitle>
								<TrendUp className="size-4 text-muted-foreground" />
							</CardHeader>
							<CardContent>
								<div className="h-[350px] w-full">
									<ResponsiveContainer width="100%" height="100%">
										<ComposedChart
											data={tvlChartData}
											margin={{ top: 5, right: 20, left: 10, bottom: 5 }}
										>
											<defs>
												<linearGradient
													id="tvlGradient"
													x1="0"
													y1="0"
													x2="0"
													y2="1"
												>
													<stop
														offset="5%"
														stopColor={CHART_COLORS.indigo}
														stopOpacity={0.3}
													/>
													<stop
														offset="95%"
														stopColor={CHART_COLORS.indigo}
														stopOpacity={0}
													/>
												</linearGradient>
											</defs>
											<CartesianGrid
												strokeDasharray="3 3"
												className="stroke-muted"
											/>
											<XAxis
												dataKey="label"
												className="text-xs"
												tick={{ fill: "hsl(var(--muted-foreground))" }}
											/>
											<YAxis
												className="text-xs"
												tick={{ fill: "hsl(var(--muted-foreground))" }}
												tickFormatter={(value) => `$${value.toLocaleString()}`}
											/>
											<Tooltip
												content={<TvlTooltip keyLabels={safeKeyLabels} />}
											/>
											<Legend />
											<Area
												type="monotone"
												dataKey="tvl"
												name="Total TVL"
												stroke={CHART_COLORS.indigo}
												strokeWidth={2}
												fill="url(#tvlGradient)"
											/>
											{contract_names.map((name, index) => {
												const safeKey = contractSafeKeys.get(name) ?? name;
												const colors = [
													CHART_COLORS.green,
													CHART_COLORS.amber,
													CHART_COLORS.red,
													CHART_COLORS.cyan,
													CHART_COLORS.pink,
													CHART_COLORS.violet,
												];
												const color = colors[index % colors.length];
												return (
													<Line
														key={safeKey}
														type="monotone"
														dataKey={safeKey}
														name={name}
														stroke={color}
														strokeWidth={1.5}
														strokeDasharray="5 3"
														dot={false}
													/>
												);
											})}
										</ComposedChart>
									</ResponsiveContainer>
								</div>
							</CardContent>
						</Card>
					</div>
				)}

				{/* wBTC Rewards + Active Depositors */}
				{(wbtcRewardsChartData.length > 0 ||
					active_depositors_timeline.length > 0) && (
					<div className="grid gap-4 md:grid-cols-2">
						{wbtcRewardsChartData.length > 0 && (
							<Card>
								<CardHeader className="flex flex-row items-center justify-between space-y-0 pb-2">
									<CardTitle className="text-sm font-medium">
										Total wBTC Rewards Distributed Over Time
									</CardTitle>
									<CurrencyBtc className="size-4 text-muted-foreground" />
								</CardHeader>
								<CardContent>
									<div className="h-[350px] w-full">
										<ResponsiveContainer width="100%" height="100%">
											<ComposedChart
												data={wbtcRewardsChartData}
												margin={{ top: 5, right: 20, left: 10, bottom: 5 }}
											>
												<defs>
													<linearGradient
														id="cumulativeBtcGradient"
														x1="0"
														y1="0"
														x2="0"
														y2="1"
													>
														<stop
															offset="5%"
															stopColor={CHART_COLORS.amber}
															stopOpacity={0.3}
														/>
														<stop
															offset="95%"
															stopColor={CHART_COLORS.amber}
															stopOpacity={0}
														/>
													</linearGradient>
												</defs>
												<CartesianGrid
													strokeDasharray="3 3"
													className="stroke-muted"
												/>
												<XAxis
													dataKey="label"
													className="text-xs"
													tick={{ fill: "hsl(var(--muted-foreground))" }}
												/>
												<YAxis
													yAxisId="daily"
													orientation="left"
													className="text-xs"
													tick={{
														fill: "hsl(var(--muted-foreground))",
														fontSize: 9,
													}}
													tickFormatter={(value) =>
														`${value.toLocaleString(undefined, { minimumFractionDigits: 8, maximumFractionDigits: 8 })} BTC`
													}
												/>
												<YAxis
													yAxisId="cumulative"
													orientation="right"
													className="text-xs"
													tick={{
														fill: "hsl(var(--muted-foreground))",
														fontSize: 9,
													}}
													tickFormatter={(value) =>
														`${value.toLocaleString(undefined, { minimumFractionDigits: 8, maximumFractionDigits: 8 })} BTC`
													}
												/>
												<Tooltip content={<WbtcRewardsTooltip />} />
												<Legend />
												<Bar
													yAxisId="daily"
													dataKey="daily"
													name="Daily Rewards"
													fill={CHART_COLORS.amber}
													radius={[4, 4, 0, 0]}
													opacity={0.7}
												/>
												<Area
													yAxisId="cumulative"
													type="monotone"
													dataKey="cumulative"
													name="Cumulative Rewards"
													stroke={CHART_COLORS.orange}
													strokeWidth={2}
													fill="url(#cumulativeBtcGradient)"
												/>
											</ComposedChart>
										</ResponsiveContainer>
									</div>
								</CardContent>
							</Card>
						)}

						{active_depositors_timeline.length > 0 && (
							<Card>
								<CardHeader className="flex flex-row items-center justify-between space-y-0 pb-2">
									<CardTitle className="text-sm font-medium">
										Unique Active Depositors Over Time
									</CardTitle>
									<Users className="size-4 text-muted-foreground" />
								</CardHeader>
								<CardContent>
									<div className="h-[350px] w-full">
										<ResponsiveContainer width="100%" height="100%">
											<AreaChart
												data={active_depositors_timeline}
												margin={{ top: 5, right: 20, left: 10, bottom: 5 }}
											>
												<defs>
													<linearGradient
														id="depositorsGradient"
														x1="0"
														y1="0"
														x2="0"
														y2="1"
													>
														<stop
															offset="5%"
															stopColor={CHART_COLORS.emerald}
															stopOpacity={0.3}
														/>
														<stop
															offset="95%"
															stopColor={CHART_COLORS.emerald}
															stopOpacity={0}
														/>
													</linearGradient>
												</defs>
												<CartesianGrid
													strokeDasharray="3 3"
													className="stroke-muted"
												/>
												<XAxis
													dataKey="label"
													className="text-xs"
													tick={{ fill: "hsl(var(--muted-foreground))" }}
												/>
												<YAxis
													className="text-xs"
													tick={{ fill: "hsl(var(--muted-foreground))" }}
													allowDecimals={false}
												/>
												<Tooltip content={<ActiveDepositorsTooltip />} />
												<Area
													type="monotone"
													dataKey="count"
													name="Active Depositors"
													stroke={CHART_COLORS.emerald}
													strokeWidth={2}
													fill="url(#depositorsGradient)"
												/>
											</AreaChart>
										</ResponsiveContainer>
									</div>
								</CardContent>
							</Card>
						)}
					</div>
				)}

				{/* Accumulated Harvest Fees + Wallets by First Connection */}
				{(harvestFeesChartData.length > 0 ||
					first_connected_wallets_timeline.length > 0) && (
					<div className="grid gap-4 md:grid-cols-2">
						{harvestFeesChartData.length > 0 && (
							<Card>
								<CardHeader className="flex flex-row items-center justify-between space-y-0 pb-2">
									<CardTitle className="text-sm font-medium">
										Accumulated Harvest Fees
									</CardTitle>
									<CurrencyBtc className="size-4 text-muted-foreground" />
								</CardHeader>
								<CardContent>
									<div className="h-[350px] w-full">
										<ResponsiveContainer width="100%" height="100%">
											<ComposedChart
												data={harvestFeesChartData}
												margin={{ top: 5, right: 8, left: 4, bottom: 5 }}
											>
												<defs>
													<linearGradient
														id="cumulativeFeesGradient"
														x1="0"
														y1="0"
														x2="0"
														y2="1"
													>
														<stop
															offset="5%"
															stopColor={CHART_COLORS.violet}
															stopOpacity={0.3}
														/>
														<stop
															offset="95%"
															stopColor={CHART_COLORS.violet}
															stopOpacity={0}
														/>
													</linearGradient>
												</defs>
												<CartesianGrid
													strokeDasharray="3 3"
													className="stroke-muted"
												/>
												<XAxis
													dataKey="label"
													className="text-xs"
													tick={{ fill: "hsl(var(--muted-foreground))" }}
												/>
												<YAxis
													yAxisId="daily"
													orientation="left"
													className="text-xs"
													width={80}
													tick={{
														fill: "hsl(var(--muted-foreground))",
														fontSize: 8,
													}}
													tickFormatter={(value) =>
														value.toLocaleString(undefined, {
															maximumFractionDigits: 0,
														})
													}
												/>
												<YAxis
													yAxisId="cumulative"
													orientation="right"
													className="text-xs"
													width={80}
													tick={{
														fill: "hsl(var(--muted-foreground))",
														fontSize: 8,
													}}
													tickFormatter={(value) =>
														value.toLocaleString(undefined, {
															maximumFractionDigits: 0,
														})
													}
												/>
												<Tooltip content={<HarvestFeesTooltip />} />
												<Legend />
												<Bar
													yAxisId="daily"
													dataKey="daily"
													name="Daily Fees (sats)"
													fill={CHART_COLORS.violet}
													radius={[4, 4, 0, 0]}
													opacity={0.7}
												/>
												<Area
													yAxisId="cumulative"
													type="monotone"
													dataKey="cumulative"
													name="Cumulative Fees (sats)"
													stroke={CHART_COLORS.purple}
													strokeWidth={2}
													fill="url(#cumulativeFeesGradient)"
												/>
											</ComposedChart>
										</ResponsiveContainer>
									</div>
								</CardContent>
							</Card>
						)}

						{first_connected_wallets_timeline.length > 0 && (
							<Card>
								<CardHeader className="flex flex-row items-center justify-between space-y-0 pb-2">
									<CardTitle className="text-sm font-medium">
										Wallets by First Connection Date
									</CardTitle>
									<Wallet className="size-4 text-muted-foreground" />
								</CardHeader>
								<CardContent>
									<div className="h-[350px] w-full">
										<ResponsiveContainer width="100%" height="100%">
											<LineChart
												data={first_connected_wallets_timeline}
												margin={{ top: 5, right: 30, left: 20, bottom: 5 }}
											>
												<CartesianGrid
													strokeDasharray="3 3"
													className="stroke-muted"
												/>
												<XAxis
													dataKey="label"
													className="text-xs"
													tick={{ fill: "hsl(var(--muted-foreground))" }}
												/>
												<YAxis
													className="text-xs"
													tick={{ fill: "hsl(var(--muted-foreground))" }}
													allowDecimals={false}
												/>
												<Tooltip />
												<Line
													type="monotone"
													dataKey="count"
													name="New Wallets"
													stroke={CHART_COLORS.indigo}
													strokeWidth={2}
													dot={{ fill: CHART_COLORS.indigo, strokeWidth: 2 }}
													activeDot={{ r: 6 }}
												/>
											</LineChart>
										</ResponsiveContainer>
									</div>
								</CardContent>
							</Card>
						)}
					</div>
				)}
			</div>
		</>
	);
}

AdminStats.layout = (page: ReactNode) => <AdminLayout>{page}</AdminLayout>;

export default AdminStats;
