"use client";

import { type ChartConfig, ChartContainer } from "@ui/components/ui/chart";
import { ScrollArea } from "@ui/components/ui/scroll-area";
import { Slider } from "@ui/components/ui/slider";
import {
	TabsTab as HorizonTab,
	Tabs as HorizonTabs,
	TabsList as HorizonTabsList,
	Tabs,
	TabsList,
	TabsPanel,
	TabsTab,
} from "@ui/components/ui/tabs";
import { useAnimatedNumber } from "@ui/hooks/use-animated-number";
import { cn } from "@ui/lib/utils";
import {
	type ChangeEvent,
	memo,
	type ReactNode,
	startTransition,
	useDeferredValue,
	useId,
	useMemo,
	useState,
} from "react";
import {
	Area,
	CartesianGrid,
	ComposedChart,
	Line,
	Tooltip,
	XAxis,
	YAxis,
} from "recharts";
import { Eyebrow } from "./eyebrow";
import { Heading } from "./heading";
import {
	clamp,
	compactCurrencyFormatter,
	currencyFormatter,
	formatInteger as formatDeposit,
	parseNumeric as parseDeposit,
} from "./simulator-utils";
import { Text } from "./text";

/* ------------------------------------------------------------------ */
/*  Constants & Data (matches apps/marketing/config/simulators.ts)     */
/* ------------------------------------------------------------------ */

const BASE_DEPOSIT = 10_000;
const MIN_DEPOSIT = 1_000;
const MAX_DEPOSIT = 1_000_000_000;
const SLIDER_MIN_DEPOSIT = 1_000;
const SLIDER_MAX_DEPOSIT = 10_000_000;
const BTC_EXIT_PRICE = 88_000;

type HorizonId = "2023-2026" | "2021-2026" | "2016-2026";
type ViewId = "chart" | "table";
type BenchmarkId = "bankDeposits" | "tBills" | "defiMoneyMarkets" | "ern";

type GrowthSnapshot = {
	label: string;
	ern: number;
	bankDeposits: number | null;
	tBills: number | null;
	defiMoneyMarkets: number | null;
};

type Scenario = {
	rangeLabel: string;
	annualized: number;
	btcAccumulated: number;
	exitPrice: number;
	returns: {
		ern: number;
		bankDeposits: number;
		tBills: number;
		defiMoneyMarkets: number;
	};
	growth: GrowthSnapshot[];
};

type LiveGrowthSnapshot = {
	label: string;
	ern: number;
	bankDeposits?: number | null;
	tBills?: number | null;
	defiMoneyMarkets?: number | null;
};

type LiveScenario = {
	rangeLabel: string;
	returnPct: number;
	btcAccumulated: number;
	exitPrice: number;
	growth: LiveGrowthSnapshot[];
};

type LiveData = Partial<Record<HorizonId, LiveScenario>>;

const horizons: Array<{ id: HorizonId; label: string }> = [
	{ id: "2023-2026", label: "3Y" },
	{ id: "2021-2026", label: "5Y" },
	{ id: "2016-2026", label: "10Y" },
];

const benchmarkOrder: BenchmarkId[] = [
	"bankDeposits",
	"tBills",
	"defiMoneyMarkets",
	"ern",
];

/*
 * Historical performance — sourced from apps/marketing/config/simulators.ts
 * Strategy: Principal Protected Long Term Bitcoin DCA
 * End date: Jan 31, 2026 · BTC exit price: $88,000
 */
const fallbackScenarios: Record<HorizonId, Scenario> = {
	"2023-2026": {
		rangeLabel: "Historical 3-year outcome",
		annualized: 6.71,
		btcAccumulated: 0.0214,
		exitPrice: BTC_EXIT_PRICE,
		returns: {
			ern: 21.44,
			bankDeposits: 2.65,
			tBills: 8.59,
			defiMoneyMarkets: 14.61,
		},
		growth: [
			{
				label: "2023",
				ern: 10_000,
				bankDeposits: 10_000,
				tBills: 10_000,
				defiMoneyMarkets: 10_000,
			},
			{
				label: "2024",
				ern: 10_907,
				bankDeposits: 10_249,
				tBills: 10_528,
				defiMoneyMarkets: 10_345,
			},
			{
				label: "Jan '26",
				ern: 12_144,
				bankDeposits: 10_265,
				tBills: 10_859,
				defiMoneyMarkets: 11_461,
			},
		],
	},
	"2021-2026": {
		rangeLabel: "Historical 5-year outcome",
		annualized: 7.86,
		btcAccumulated: 0.0523,
		exitPrice: BTC_EXIT_PRICE,
		returns: {
			ern: 46.02,
			bankDeposits: 3.35,
			tBills: 10.95,
			defiMoneyMarkets: 25.05,
		},
		growth: [
			{
				label: "2021",
				ern: 10_000,
				bankDeposits: 10_000,
				tBills: 10_000,
				defiMoneyMarkets: 10_000,
			},
			{
				label: "2022",
				ern: 11_382,
				bankDeposits: 10_006,
				tBills: 10_004,
				defiMoneyMarkets: 10_685,
			},
			{
				label: "2023",
				ern: 12_024,
				bankDeposits: 10_056,
				tBills: 10_217,
				defiMoneyMarkets: 10_912,
			},
			{
				label: "2024",
				ern: 13_115,
				bankDeposits: 10_306,
				tBills: 10_756,
				defiMoneyMarkets: 11_289,
			},
			{
				label: "Jan '26",
				ern: 14_602,
				bankDeposits: 10_335,
				tBills: 11_095,
				defiMoneyMarkets: 12_505,
			},
		],
	},
	"2016-2026": {
		rangeLabel: "Historical 10-year outcome",
		annualized: 28.27,
		btcAccumulated: 1.3804,
		exitPrice: BTC_EXIT_PRICE,
		returns: {
			ern: 1114.75,
			bankDeposits: 6.43,
			tBills: 28.12,
			defiMoneyMarkets: 55,
		},
		growth: [
			{
				label: "2016",
				ern: 10_000,
				bankDeposits: 10_000,
				tBills: 10_000,
				defiMoneyMarkets: 10_000,
			},
			{
				label: "2017",
				ern: 95_214,
				bankDeposits: 10_006,
				tBills: 10_032,
				defiMoneyMarkets: 10_550,
			},
			{
				label: "2018",
				ern: 107_367,
				bankDeposits: 10_012,
				tBills: 10_127,
				defiMoneyMarkets: 11_130,
			},
			{
				label: "2019",
				ern: 114_813,
				bankDeposits: 10_020,
				tBills: 10_325,
				defiMoneyMarkets: 11_742,
			},
			{
				label: "2020",
				ern: 121_352,
				bankDeposits: 10_030,
				tBills: 10_540,
				defiMoneyMarkets: 12_388,
			},
			{
				label: "2021",
				ern: 125_796,
				bankDeposits: 10_036,
				tBills: 10_579,
				defiMoneyMarkets: 13_070,
			},
			{
				label: "2022",
				ern: 126_905,
				bankDeposits: 10_042,
				tBills: 10_583,
				defiMoneyMarkets: 13_965,
			},
			{
				label: "2023",
				ern: 128_454,
				bankDeposits: 10_092,
				tBills: 10_808,
				defiMoneyMarkets: 14_447,
			},
			{
				label: "2024",
				ern: 130_187,
				bankDeposits: 10_344,
				tBills: 11_379,
				defiMoneyMarkets: 15_211,
			},
			{
				label: "Jan '26",
				ern: 121_475,
				bankDeposits: 10_643,
				tBills: 12_812,
				defiMoneyMarkets: 15_500,
			},
		],
	},
};

/* ------------------------------------------------------------------ */
/*  Helpers                                                            */
/* ------------------------------------------------------------------ */

function depositToSlider(value: number) {
	const clamped = clamp(value, SLIDER_MIN_DEPOSIT, SLIDER_MAX_DEPOSIT);
	const minLog = Math.log10(SLIDER_MIN_DEPOSIT);
	const maxLog = Math.log10(SLIDER_MAX_DEPOSIT);
	return ((Math.log10(clamped) - minLog) / (maxLog - minLog)) * 100;
}

function sliderToDeposit(value: number) {
	const minLog = Math.log10(SLIDER_MIN_DEPOSIT);
	const maxLog = Math.log10(SLIDER_MAX_DEPOSIT);
	const exponent = minLog + ((maxLog - minLog) * value) / 100;
	return Math.round(10 ** exponent / 250) * 250;
}

function getSliderScalarValue(value: number | readonly number[] | undefined) {
	return Array.isArray(value) ? (value[0] ?? 0) : (value ?? 0);
}

/* ------------------------------------------------------------------ */
/*  Chart config                                                       */
/* ------------------------------------------------------------------ */

const benchmarkColors: Record<BenchmarkId, string> = {
	ern: "var(--primary)",
	defiMoneyMarkets: "var(--accent-emerald)",
	tBills: "var(--accent-blue)",
	bankDeposits: "var(--muted-foreground)",
};

const monthLabels = [
	"Jan",
	"Feb",
	"Mar",
	"Apr",
	"May",
	"Jun",
	"Jul",
	"Aug",
	"Sep",
	"Oct",
	"Nov",
	"Dec",
] as const;

type ChartPoint = {
	axisLabel: string;
	tooltipLabel: string;
	tableLabel: string;
	ern: number;
	bankDeposits: number | null;
	tBills: number | null;
	defiMoneyMarkets: number | null;
};

function parseMonthLabel(label: string) {
	const match = label.match(/^(\d{4})-(\d{2})$/);
	if (!match) return null;

	return {
		year: Number(match[1]),
		monthIndex: Number(match[2]) - 1,
	};
}

function formatChartPoint(point: GrowthSnapshot, index: number, total: number) {
	const parsedMonth = parseMonthLabel(point.label);

	if (!parsedMonth) {
		return {
			axisLabel: point.label,
			tooltipLabel: point.label,
			tableLabel: point.label,
			ern: point.ern,
			bankDeposits: point.bankDeposits,
			tBills: point.tBills,
			defiMoneyMarkets: point.defiMoneyMarkets,
		} satisfies ChartPoint;
	}

	const { year, monthIndex } = parsedMonth;
	const monthName = monthLabels[Math.max(monthIndex, 0)];
	const isFirst = index === 0;
	const isFinal = index === total - 1;

	return {
		axisLabel:
			isFirst || isFinal
				? `${monthName} '${String(year).slice(-2)}`
				: monthIndex === 0
					? String(year)
					: "",
		tooltipLabel: `${monthName} ${year}`,
		tableLabel: `${monthName} ${year}`,
		ern: point.ern,
		bankDeposits: point.bankDeposits,
		tBills: point.tBills,
		defiMoneyMarkets: point.defiMoneyMarkets,
	} satisfies ChartPoint;
}

function hasSeriesData(
	data: Array<Record<string, number | string | null>>,
	key: BenchmarkId,
) {
	return data.some((point) => typeof point[key] === "number");
}

/* ------------------------------------------------------------------ */
/*  CustomTooltip                                                      */
/* ------------------------------------------------------------------ */

function CustomTooltip({
	active,
	payload,
	label,
	labels,
	deposit,
}: {
	active?: boolean;
	payload?: Array<{ dataKey: string; value: number; color: string }>;
	label?: string;
	labels: YieldSimulatorLabels;
	deposit: number;
}) {
	if (!active || !payload?.length) return null;

	const benchmarkLabels: Record<string, string> = {
		ern: labels.ernHeader,
		defiMoneyMarkets: labels.aaveHeader,
		tBills: labels.treasuriesHeader,
		bankDeposits: labels.banksHeader,
	};

	const order = ["ern", "defiMoneyMarkets", "tBills", "bankDeposits"];
	const sorted = order
		.map((key) => payload.find((p) => p.dataKey === key))
		.filter(Boolean) as typeof payload;

	const ernValue = sorted.find((p) => p.dataKey === "ern")?.value ?? 0;
	const banksValue = sorted.find((p) => p.dataKey === "bankDeposits")?.value;
	const vsBanks = typeof banksValue === "number" ? ernValue - banksValue : null;

	return (
		<div className="rounded-lg bg-background p-4 text-xs">
			<Eyebrow as="p" className="mb-3">
				{label}
			</Eyebrow>
			<div className="flex flex-col gap-2">
				{sorted.map((entry) => {
					const pctGain = ((entry.value - deposit) / deposit) * 100;
					const isErn = entry.dataKey === "ern";
					return (
						<div key={entry.dataKey} className="flex items-center gap-2">
							<span
								className="size-2 shrink-0 rounded-full"
								style={{
									backgroundColor:
										benchmarkColors[entry.dataKey as BenchmarkId],
								}}
							/>
							<span className="flex-1 text-muted-foreground">
								{benchmarkLabels[entry.dataKey] ?? entry.dataKey}
							</span>
							<span className="font-mono font-medium tabular-nums text-foreground">
								{compactCurrencyFormatter.format(entry.value)}
							</span>
							<span
								className={cn(
									"font-mono tabular-nums",
									isErn ? "text-primary" : "text-muted-foreground",
								)}
							>
								{pctGain >= 0 ? "+" : ""}
								{pctGain >= 100
									? `${Math.round(pctGain)}%`
									: `${pctGain.toFixed(1)}%`}
							</span>
						</div>
					);
				})}
			</div>
			{vsBanks !== null ? (
				<div className="mt-3 flex flex-col gap-3">
					<div className="h-px bg-foreground/5" />
					<span className="font-mono text-muted-foreground">
						{labels.vsLabel}{" "}
						<span className="font-medium text-primary">
							{vsBanks >= 0 ? "+" : "−"}
							{compactCurrencyFormatter.format(Math.abs(vsBanks))}
						</span>
					</span>
				</div>
			) : null}
		</div>
	);
}

/* ------------------------------------------------------------------ */
/*  ChartCursor                                                        */
/* ------------------------------------------------------------------ */

function ChartCursor({
	points,
	height,
}: {
	points?: Array<{ x: number; y: number }>;
	height?: number;
}) {
	if (!points?.[0] || !height) return null;
	return (
		<line
			x1={points[0].x}
			y1={0}
			x2={points[0].x}
			y2={height}
			stroke="var(--muted-foreground)"
			strokeOpacity={0.5}
			strokeWidth={1}
		/>
	);
}

/* ------------------------------------------------------------------ */
/*  GrowthLineChart                                                    */
/* ------------------------------------------------------------------ */

const GrowthLineChart = memo(function GrowthLineChart({
	data,
	labels,
	deposit,
	className,
}: {
	data: ChartPoint[];
	labels: YieldSimulatorLabels;
	deposit: number;
	className?: string;
}) {
	const chartConfig: ChartConfig = {
		ern: { label: labels.ernHeader, color: benchmarkColors.ern },
		defiMoneyMarkets: {
			label: labels.aaveHeader,
			color: benchmarkColors.defiMoneyMarkets,
		},
		tBills: {
			label: labels.treasuriesHeader,
			color: benchmarkColors.tBills,
		},
		bankDeposits: {
			label: labels.banksHeader,
			color: benchmarkColors.bankDeposits,
		},
	};

	const yMax = useMemo(() => {
		const ernValues = data
			.map((point) => point.ern)
			.filter((value): value is number => typeof value === "number");

		return Math.max(...ernValues, deposit);
	}, [data, deposit]);
	const showBankDeposits = useMemo(
		() => hasSeriesData(data, "bankDeposits"),
		[data],
	);
	const showTBills = useMemo(() => hasSeriesData(data, "tBills"), [data]);
	const showDefiMoneyMarkets = useMemo(
		() => hasSeriesData(data, "defiMoneyMarkets"),
		[data],
	);

	return (
		<ChartContainer
			config={chartConfig}
			className={cn("min-h-0 flex-1 aspect-auto", className)}
			role="img"
			aria-label="Portfolio growth chart showing Ern outperforming banks, treasuries, and Aave"
		>
			<ComposedChart
				data={data}
				margin={{ top: 12, right: 12, bottom: 0, left: 0 }}
			>
				<defs>
					<linearGradient id="ernGradient" x1="0" y1="0" x2="0" y2="1">
						<stop offset="0%" stopColor="var(--primary)" stopOpacity={0.15} />
						<stop offset="100%" stopColor="var(--primary)" stopOpacity={0} />
					</linearGradient>
				</defs>
				<CartesianGrid
					horizontal
					vertical={false}
					strokeDasharray="2 6"
					stroke="currentColor"
					strokeOpacity={0.07}
				/>
				<XAxis
					dataKey="tooltipLabel"
					axisLine={false}
					tickLine={false}
					tickFormatter={(_value, index) => data[index]?.axisLabel ?? ""}
					tick={{
						fontSize: 10,
						fontFamily: "var(--font-mono)",
						fill: "var(--muted-foreground)",
					}}
					dy={8}
				/>
				<YAxis
					axisLine={false}
					tickLine={false}
					domain={[deposit, yMax]}
					tickCount={5}
					tickFormatter={(v: number) => compactCurrencyFormatter.format(v)}
					tick={{
						fontSize: 10,
						fontFamily: "var(--font-mono)",
						fill: "var(--muted-foreground)",
					}}
					width={56}
				/>
				<Tooltip
					content={<CustomTooltip labels={labels} deposit={deposit} />}
					cursor={<ChartCursor />}
				/>
				{/* Area first = bottom layer, so benchmark lines render on top of the gradient */}
				<Area
					type="monotone"
					dataKey="ern"
					stroke={benchmarkColors.ern}
					strokeWidth={2.5}
					fill="url(#ernGradient)"
					dot={(props: Record<string, unknown>) => {
						const { cx, cy, index } = props as {
							cx: number;
							cy: number;
							index: number;
						};
						if (index !== data.length - 1) return <g key={index} />;
						return (
							<circle
								key={index}
								cx={cx}
								cy={cy}
								r={4}
								fill={benchmarkColors.ern}
							/>
						);
					}}
					activeDot={{ r: 5, fill: benchmarkColors.ern, stroke: "none" }}
					animationBegin={250}
					animationDuration={500}
					animationEasing="ease-out"
				/>
				{showBankDeposits ? (
					<Line
						type="monotone"
						dataKey="bankDeposits"
						stroke={benchmarkColors.bankDeposits}
						strokeWidth={1.5}
						strokeOpacity={0.7}
						strokeDasharray="4 4"
						dot={false}
						activeDot={false}
						animationBegin={0}
						animationDuration={400}
						animationEasing="ease-out"
					/>
				) : null}
				{showTBills ? (
					<Line
						type="monotone"
						dataKey="tBills"
						stroke={benchmarkColors.tBills}
						strokeWidth={1.5}
						strokeOpacity={0.7}
						strokeDasharray="4 4"
						dot={false}
						activeDot={false}
						animationBegin={0}
						animationDuration={400}
						animationEasing="ease-out"
					/>
				) : null}
				{showDefiMoneyMarkets ? (
					<Line
						type="monotone"
						dataKey="defiMoneyMarkets"
						stroke={benchmarkColors.defiMoneyMarkets}
						strokeWidth={1.5}
						strokeOpacity={0.7}
						strokeDasharray="4 4"
						dot={false}
						activeDot={false}
						animationBegin={0}
						animationDuration={400}
						animationEasing="ease-out"
					/>
				) : null}
			</ComposedChart>
		</ChartContainer>
	);
});

/* ------------------------------------------------------------------ */
/*  ChartLegendRow                                                     */
/* ------------------------------------------------------------------ */

const legendLines: Array<{
	id: BenchmarkId;
	dashClass: string;
}> = [
	{ id: "ern", dashClass: "border-t-[2.5px] border-solid border-primary" },
	{
		id: "defiMoneyMarkets",
		dashClass: "border-t-[1.5px] border-dashed border-accent-emerald",
	},
	{
		id: "tBills",
		dashClass: "border-t-[1.5px] border-dashed border-accent-blue",
	},
	{
		id: "bankDeposits",
		dashClass: "border-t-[1.5px] border-dashed border-muted-foreground",
	},
];

const ChartLegendRow = memo(function ChartLegendRow({
	labels,
	data,
}: {
	labels: YieldSimulatorLabels;
	data: ChartPoint[];
}) {
	const benchmarkLabels: Record<BenchmarkId, string> = {
		ern: labels.ernHeader,
		defiMoneyMarkets: labels.aaveHeader,
		tBills: labels.treasuriesHeader,
		bankDeposits: labels.banksHeader,
	};
	const visibleLegendLines = useMemo(
		() =>
			legendLines.filter(({ id }) => id === "ern" || hasSeriesData(data, id)),
		[data],
	);

	return (
		<div className="flex flex-wrap items-center gap-x-5 gap-y-2">
			{visibleLegendLines.map(({ id, dashClass }) => (
				<div key={id} className="flex items-center gap-1.5">
					<span className={cn("w-5", dashClass)} />
					<Eyebrow as="span" size="sm">
						{benchmarkLabels[id]}
					</Eyebrow>
				</div>
			))}
		</div>
	);
});

/* ------------------------------------------------------------------ */
/*  FinalBalances                                                      */
/* ------------------------------------------------------------------ */

const FinalBalances = memo(function FinalBalances({
	values,
	ernValue,
	labels,
}: {
	values: Record<BenchmarkId, number>;
	ernValue: number;
	labels: YieldSimulatorLabels;
}) {
	const benchmarkLabels: Record<BenchmarkId, string> = {
		bankDeposits: labels.banksHeader,
		tBills: labels.treasuriesHeader,
		defiMoneyMarkets: labels.aaveHeader,
		ern: labels.ernHeader,
	};

	return (
		<div className="grid grid-cols-2 gap-3 md:grid-cols-4">
			{benchmarkOrder.map((id) => {
				const isErn = id === "ern";
				const diff = isErn
					? values.ern - values.bankDeposits
					: values[id] - ernValue;

				return (
					<div
						key={id}
						className={cn(
							"flex flex-col gap-1 rounded-[10px] p-5",
							isErn ? "bg-primary/8" : "bg-foreground/5",
						)}
					>
						<div className="flex items-center gap-2">
							<span
								className="size-2 shrink-0 rounded-full"
								style={{ backgroundColor: benchmarkColors[id] }}
							/>
							<Eyebrow as="p" size="sm" tone={isErn ? "primary" : "default"}>
								{benchmarkLabels[id]}
							</Eyebrow>
						</div>
						<span
							className={cn(
								"font-display text-[28px] font-normal tracking-tight leading-tight",
								isErn ? "text-primary" : "text-foreground",
							)}
						>
							{compactCurrencyFormatter.format(values[id])}
						</span>
						<span
							className={cn(
								"font-mono text-sm tabular-nums",
								isErn ? "text-primary" : "text-muted-foreground",
							)}
						>
							{diff >= 0 ? "+" : ""}
							{compactCurrencyFormatter.format(diff)}{" "}
							{isErn ? labels.vsLabel : `vs ${labels.ernHeader}`}
						</span>
					</div>
				);
			})}
		</div>
	);
});

/* ------------------------------------------------------------------ */
/*  GrowthTable                                                        */
/* ------------------------------------------------------------------ */

const GrowthTable = memo(function GrowthTable({
	rows,
	headers,
	visibleColumns,
}: {
	rows: Array<{
		label: string;
		banks: number | null;
		treasuries: number | null;
		aave: number | null;
		ern: number;
	}>;
	headers: {
		year: string;
		banks: string;
		treasuries: string;
		aave: string;
		ern: string;
	};
	visibleColumns: Array<"banks" | "treasuries" | "aave" | "ern">;
}) {
	return (
		<div className="overflow-x-auto">
			<table className="w-full min-w-[480px]">
				<thead>
					<tr>
						<th className="pb-4 text-left font-mono text-[10px] font-normal uppercase tracking-[0.14em] text-muted-foreground">
							{headers.year}
						</th>
						{visibleColumns.includes("banks") ? (
							<th className="pb-4 text-right font-mono text-[10px] font-normal uppercase tracking-[0.14em] text-muted-foreground">
								{headers.banks}
							</th>
						) : null}
						{visibleColumns.includes("treasuries") ? (
							<th className="pb-4 text-right font-mono text-[10px] font-normal uppercase tracking-[0.14em] text-muted-foreground">
								{headers.treasuries}
							</th>
						) : null}
						{visibleColumns.includes("aave") ? (
							<th className="pb-4 text-right font-mono text-[10px] font-normal uppercase tracking-[0.14em] text-muted-foreground">
								{headers.aave}
							</th>
						) : null}
						<th className="pb-4 text-right font-mono text-[10px] font-normal uppercase tracking-[0.14em] text-primary">
							{headers.ern}
						</th>
					</tr>
				</thead>
				<tbody>
					{rows.map((row, index) => (
						<tr
							key={row.label}
							className={cn("rounded-lg", index % 2 === 0 && "bg-foreground/5")}
						>
							<td className="rounded-l-lg py-3 pl-3 font-mono text-sm text-muted-foreground">
								{row.label}
							</td>
							{visibleColumns.includes("banks") ? (
								<td className="py-3 text-right font-mono text-sm tabular-nums text-muted-foreground/60">
									{row.banks === null
										? "—"
										: compactCurrencyFormatter.format(row.banks)}
								</td>
							) : null}
							{visibleColumns.includes("treasuries") ? (
								<td className="py-3 text-right font-mono text-sm tabular-nums text-muted-foreground/70">
									{row.treasuries === null
										? "—"
										: compactCurrencyFormatter.format(row.treasuries)}
								</td>
							) : null}
							{visibleColumns.includes("aave") ? (
								<td className="py-3 text-right font-mono text-sm tabular-nums text-muted-foreground/80">
									{row.aave === null
										? "—"
										: compactCurrencyFormatter.format(row.aave)}
								</td>
							) : null}
							<td className="rounded-r-lg py-3 pr-3 text-right font-mono text-sm font-medium tabular-nums text-primary">
								{compactCurrencyFormatter.format(row.ern)}
							</td>
						</tr>
					))}
				</tbody>
			</table>
		</div>
	);
});

/* ------------------------------------------------------------------ */
/*  YieldSimulatorSection                                              */
/* ------------------------------------------------------------------ */

interface YieldSimulatorLabels {
	initialDeposit: string;
	timeHorizon: string;
	view: string;
	chart: string;
	table: string;
	yourPortfolio: string;
	btcAccumulated: string;
	btcValue: string;
	btcExit: string;
	yearHeader: string;
	banksHeader: string;
	treasuriesHeader: string;
	aaveHeader: string;
	ernHeader: string;
	sliderMin: string;
	sliderMax: string;
	vsLabel: string;
	earnedBtcLabel: string;
	finalBalancesLabel: string;
	methodologyNote: string;
}

const defaultLabels: YieldSimulatorLabels = {
	initialDeposit: "Initial Deposit",
	timeHorizon: "Time Horizon",
	view: "View",
	chart: "Chart",
	table: "Table",
	yourPortfolio: "Your Portfolio",
	btcAccumulated: "BTC Accumulated",
	btcValue: "BTC Value",
	btcExit: "BTC exit",
	yearHeader: "Year",
	banksHeader: "Banks",
	treasuriesHeader: "Treasuries",
	aaveHeader: "Aave",
	ernHeader: "Ern",
	sliderMin: "$1k",
	sliderMax: "$10m",
	vsLabel: "vs Banks",
	earnedBtcLabel: "Earned BTC",
	finalBalancesLabel: "Final Balances",
	methodologyNote:
		"Sources: ERN public API monthly growth, FRED savings rates, FRED 3M T-bills. Aave is modeled from the current benchmark assumptions.",
};

interface YieldSimulatorSectionProps {
	eyebrow?: string;
	heading?: ReactNode;
	description?: string;
	labels?: Partial<YieldSimulatorLabels>;
	liveData?: LiveData;
	className?: string;
}

function YieldSimulatorSection({
	eyebrow = "Benchmark",
	heading = "Yield Simulator",
	description = "Bitcoin historical performance vs benchmark rates. Based on a principal-protected long-term Bitcoin DCA strategy.",
	labels: labelOverrides,
	liveData,
	className,
}: YieldSimulatorSectionProps) {
	const labels = useMemo(
		() => ({ ...defaultLabels, ...labelOverrides }),
		[labelOverrides],
	);
	const depositLabelId = useId();
	const scenarios = useMemo<Record<HorizonId, Scenario>>(() => {
		if (!liveData) return fallbackScenarios;

		return Object.fromEntries(
			horizons.map(({ id }) => {
				const fallbackScenario = fallbackScenarios[id];
				const liveScenario = liveData[id];

				if (!liveScenario) {
					return [id, fallbackScenario];
				}

				const liveGrowth = new Map(
					liveScenario.growth.map((point) => [point.label, point.ern]),
				);

				return [
					id,
					{
						...fallbackScenario,
						rangeLabel: liveScenario.rangeLabel,
						btcAccumulated: liveScenario.btcAccumulated,
						exitPrice: liveScenario.exitPrice,
						returns: {
							...fallbackScenario.returns,
							ern: liveScenario.returnPct,
						},
						growth:
							liveScenario.growth.length > fallbackScenario.growth.length
								? liveScenario.growth.map((point) => ({
										label: point.label,
										ern: point.ern,
										bankDeposits: point.bankDeposits ?? null,
										tBills: point.tBills ?? null,
										defiMoneyMarkets: point.defiMoneyMarkets ?? null,
									}))
								: fallbackScenario.growth.map((point) => ({
										...point,
										ern: liveGrowth.get(point.label) ?? point.ern,
									})),
					},
				];
			}),
		) as Record<HorizonId, Scenario>;
	}, [liveData]);
	const [selectedHorizon, setSelectedHorizon] =
		useState<HorizonId>("2021-2026");
	const [selectedView, setSelectedView] = useState<ViewId>("chart");
	const [deposit, setDeposit] = useState(25_000);
	const [sliderValue, setSliderValue] = useState(() => depositToSlider(25_000));
	const [depositInput, setDepositInput] = useState(formatDeposit(25_000));
	const deferredDeposit = useDeferredValue(deposit);

	const scenario = scenarios[selectedHorizon];
	const isMonthlyScenario = Boolean(
		parseMonthLabel(scenario.growth[0]?.label ?? ""),
	);

	const computed = useMemo(() => {
		const scale = deferredDeposit / BASE_DEPOSIT;
		const latestGrowthPoint = scenario.growth.at(-1);
		const values: Record<BenchmarkId, number> = {
			bankDeposits:
				latestGrowthPoint && latestGrowthPoint.bankDeposits !== null
					? latestGrowthPoint.bankDeposits * scale
					: deferredDeposit * (1 + scenario.returns.bankDeposits / 100),
			tBills:
				latestGrowthPoint && latestGrowthPoint.tBills !== null
					? latestGrowthPoint.tBills * scale
					: deferredDeposit * (1 + scenario.returns.tBills / 100),
			defiMoneyMarkets:
				latestGrowthPoint && latestGrowthPoint.defiMoneyMarkets !== null
					? latestGrowthPoint.defiMoneyMarkets * scale
					: deferredDeposit * (1 + scenario.returns.defiMoneyMarkets / 100),
			ern:
				latestGrowthPoint && latestGrowthPoint.ern > 0
					? latestGrowthPoint.ern * scale
					: deferredDeposit * (1 + scenario.returns.ern / 100),
		};

		const vsBanks = values.ern - values.bankDeposits;
		const vsBanksMultiple =
			values.bankDeposits > 0
				? (values.ern - deferredDeposit) /
					Math.max(values.bankDeposits - deferredDeposit, 1)
				: 0;

		return {
			btcAccumulated: scenario.btcAccumulated * scale,
			btcValue: scenario.btcAccumulated * scale * scenario.exitPrice,
			totalPortfolio: values.ern,
			returnPct: scenario.returns.ern,
			values,
			vsBanks,
			vsBanksMultiple,
		};
	}, [deferredDeposit, scenario]);

	const chartData = useMemo(() => {
		const scale = deferredDeposit / BASE_DEPOSIT;
		return scenario.growth.map((point, index, allPoints) => {
			const formattedPoint = formatChartPoint(point, index, allPoints.length);

			return {
				...formattedPoint,
				ern: Math.round(formattedPoint.ern * scale),
				bankDeposits:
					formattedPoint.bankDeposits === null
						? null
						: Math.round(formattedPoint.bankDeposits * scale),
				tBills:
					formattedPoint.tBills === null
						? null
						: Math.round(formattedPoint.tBills * scale),
				defiMoneyMarkets:
					formattedPoint.defiMoneyMarkets === null
						? null
						: Math.round(formattedPoint.defiMoneyMarkets * scale),
			};
		});
	}, [deferredDeposit, scenario]);

	const tableRows = useMemo(() => {
		return [...chartData].reverse().map((point) => ({
			label: point.tableLabel,
			banks: point.bankDeposits,
			treasuries: point.tBills,
			aave: point.defiMoneyMarkets,
			ern: point.ern,
		}));
	}, [chartData]);
	const visibleTableColumns = useMemo(
		() =>
			[
				hasSeriesData(chartData, "bankDeposits") ? "banks" : null,
				hasSeriesData(chartData, "tBills") ? "treasuries" : null,
				hasSeriesData(chartData, "defiMoneyMarkets") ? "aave" : null,
				"ern",
			].filter(Boolean) as Array<"banks" | "treasuries" | "aave" | "ern">,
		[chartData],
	);

	const animatedPortfolio = useAnimatedNumber(computed.totalPortfolio, 700);
	const animatedBtc = useAnimatedNumber(computed.btcAccumulated, 650);

	const syncDeposit = (nextDeposit: number) => {
		const clampedValue = clamp(nextDeposit, MIN_DEPOSIT, MAX_DEPOSIT);
		setSliderValue(depositToSlider(clampedValue));
		setDepositInput(formatDeposit(clampedValue));
		startTransition(() => {
			setDeposit(clampedValue);
		});
	};

	const handleInputChange = (event: ChangeEvent<HTMLInputElement>) => {
		const rawValue = event.target.value.replace(/[^\d]/g, "");

		if (rawValue.length === 0) {
			setDepositInput("");
			return;
		}

		const parsed = parseDeposit(rawValue);

		if (Number.isNaN(parsed)) {
			return;
		}

		setDepositInput(formatDeposit(parsed));

		if (parsed >= MIN_DEPOSIT) {
			const clampedValue = clamp(parsed, MIN_DEPOSIT, MAX_DEPOSIT);
			setSliderValue(depositToSlider(clampedValue));
			startTransition(() => {
				setDeposit(clampedValue);
			});
		}
	};

	return (
		<section className={cn("bg-card py-14 md:py-32", className)}>
			<div className="container">
				{/* Section header */}
				<div className="flex flex-col gap-6 lg:flex-row lg:items-end lg:justify-between">
					<div className="flex flex-col gap-6">
						{eyebrow && <Eyebrow as="p">{eyebrow}</Eyebrow>}
						<Heading as="h2" size="xl">
							{heading}
						</Heading>
					</div>
					{description && (
						<div className="lg:max-w-[320px]">
							<Text>{description}</Text>
						</div>
					)}
				</div>

				{/* Zone 1 + Zone 2: Controls + Chart in one card */}
				<Tabs
					className="mt-12"
					onValueChange={(value) => setSelectedView(value as ViewId)}
					value={selectedView}
				>
					<div className="overflow-hidden rounded-xl bg-foreground/5">
						<div className="grid grid-cols-1 lg:grid-cols-[300px_1fr] lg:items-stretch">
							{/* Zone 1: Controls + Stats */}
							<div className="flex flex-col gap-6 bg-background/[0.2] p-4 sm:p-6">
								{/* Deposit input */}
								<div>
									<Eyebrow as="p" id={depositLabelId}>
										{labels.initialDeposit}
									</Eyebrow>
									<div className="mt-3 flex items-center gap-2">
										<div className="flex min-w-0 flex-1 items-baseline gap-1">
											<span className="text-foreground/60">$</span>
											<input
												aria-labelledby={depositLabelId}
												className="min-w-0 flex-1 bg-transparent font-display text-xl leading-none tracking-tight text-foreground outline-none tabular-nums placeholder:text-muted-foreground/60"
												inputMode="numeric"
												onBlur={() =>
													syncDeposit(parseDeposit(depositInput) || deposit)
												}
												onChange={handleInputChange}
												onFocus={(e) => {
													e.target.select();
												}}
												placeholder="25,000"
												value={depositInput}
											/>
										</div>
										<Eyebrow as="span" size="sm" className="shrink-0">
											USDC
										</Eyebrow>
									</div>
									<div className="mt-4">
										<Slider
											max={100}
											min={0}
											onValueChange={(values) => {
												const sv = getSliderScalarValue(values);
												setSliderValue(sv);
												const nextDeposit = sliderToDeposit(sv);
												setDepositInput(formatDeposit(nextDeposit));
											}}
											onValueCommitted={(values) => {
												syncDeposit(
													sliderToDeposit(getSliderScalarValue(values)),
												);
											}}
											step={0.1}
											value={[sliderValue]}
										/>
										<div className="mt-2 flex justify-between">
											<Eyebrow as="span" size="sm">
												{labels.sliderMin}
											</Eyebrow>
											<Eyebrow as="span" size="sm">
												{labels.sliderMax}
											</Eyebrow>
										</div>
									</div>
								</div>

								{/* Deposit presets */}
								<div className="flex flex-wrap gap-2">
									{[10_000, 50_000, 100_000, 1_000_000].map((preset) => (
										<button
											key={preset}
											type="button"
											onClick={() => syncDeposit(preset)}
											className={cn(
												"rounded-lg px-3 py-1.5 font-mono text-xs tabular-nums transition-colors",
												deposit === preset
													? "bg-foreground/10 text-foreground"
													: "bg-foreground/5 text-muted-foreground hover:bg-foreground/7",
											)}
										>
											{compactCurrencyFormatter
												.format(preset)
												.replace(".0", "")}
										</button>
									))}
								</div>

								{/* Time horizon */}
								<div>
									<Eyebrow as="p">{labels.timeHorizon}</Eyebrow>
									<div className="mt-3">
										<HorizonTabs
											value={selectedHorizon}
											onValueChange={(value) => {
												setSelectedHorizon(value as HorizonId);
											}}
										>
											<HorizonTabsList>
												{horizons.map((horizon) => (
													<HorizonTab
														size="sm"
														className="min-w-10"
														key={horizon.id}
														value={horizon.id}
													>
														{horizon.label}
													</HorizonTab>
												))}
											</HorizonTabsList>
										</HorizonTabs>
									</div>
								</div>

								{/* Stats pushed to bottom — hidden on mobile, shown below chart instead */}
								<div className="mt-auto hidden flex-col gap-4 lg:flex">
									<div className="flex flex-col gap-3">
										<div className="flex items-baseline gap-1.5">
											<span className="font-mono text-lg font-medium tabular-nums text-primary">
												+{compactCurrencyFormatter.format(computed.vsBanks)}
											</span>
											<Eyebrow as="span" size="sm">
												{labels.vsLabel}
											</Eyebrow>
										</div>
										<div className="flex items-baseline gap-1.5">
											<span className="font-mono text-lg font-medium tabular-nums text-foreground">
												{computed.vsBanksMultiple.toFixed(1)}x
											</span>
											<Eyebrow as="span" size="sm">
												{labels.vsLabel}
											</Eyebrow>
										</div>
										<div className="flex items-baseline gap-1.5">
											<span className="font-mono text-lg font-medium tabular-nums text-foreground">
												{animatedBtc.toFixed(4)}
											</span>
											<Eyebrow as="span" size="sm">
												{labels.earnedBtcLabel}
											</Eyebrow>
										</div>
									</div>
								</div>
							</div>

							{/* Zone 2: Visualization */}
							<div className="flex flex-col gap-4 p-4 sm:p-6">
								{/* Portfolio header */}
								<div className="flex flex-col gap-4">
									<div className="flex items-start justify-between gap-4">
										<Eyebrow as="p">{labels.yourPortfolio}</Eyebrow>
										<TabsList>
											<TabsTab size="sm" value="chart">
												{labels.chart}
											</TabsTab>
											<TabsTab size="sm" value="table">
												{labels.table}
											</TabsTab>
										</TabsList>
									</div>
									<div className="flex items-baseline">
										<Heading as="p" size="2xl" tone="primary">
											{currencyFormatter.format(Math.round(animatedPortfolio))}
										</Heading>
										<span className="ml-2 font-mono text-base tabular-nums text-primary">
											+{computed.returnPct.toFixed(1)}%
										</span>
									</div>
									<div className="flex gap-6">
										<div>
											<Eyebrow as="p" size="sm">
												{labels.btcAccumulated}
											</Eyebrow>
											<span className="mt-0.5 block font-mono text-sm tabular-nums text-foreground">
												{animatedBtc.toFixed(4)} BTC
											</span>
										</div>
										<div>
											<Eyebrow as="p" size="sm">
												{labels.btcValue}
											</Eyebrow>
											<span className="mt-0.5 block font-mono text-sm tabular-nums text-foreground">
												~{compactCurrencyFormatter.format(computed.btcValue)}
											</span>
										</div>
									</div>
								</div>

								{/* Chart / Table — shared fixed height */}
								<div className="h-[360px] md:h-[420px]">
									<TabsPanel
										value="chart"
										className="flex h-full flex-col gap-4"
									>
										{selectedView === "chart" ? (
											<>
												<GrowthLineChart
													data={chartData}
													labels={labels}
													deposit={deferredDeposit}
												/>
												<ChartLegendRow labels={labels} data={chartData} />
											</>
										) : null}
									</TabsPanel>

									<TabsPanel value="table" className="h-full">
										{selectedView === "table" ? (
											<ScrollArea className="h-full" scrollFade>
												<GrowthTable
													rows={tableRows}
													headers={{
														year: labels.yearHeader,
														banks: labels.banksHeader,
														treasuries: labels.treasuriesHeader,
														aave: labels.aaveHeader,
														ern: labels.ernHeader,
													}}
													visibleColumns={visibleTableColumns}
												/>
											</ScrollArea>
										) : null}
									</TabsPanel>
								</div>
							</div>
						</div>

						{/* Mobile-only stats (hidden on desktop where they appear in sidebar) */}
						<div className="flex flex-wrap gap-x-6 gap-y-3 px-4 pb-4 sm:px-6 sm:pb-6 lg:hidden">
							<div className="flex items-baseline gap-1.5">
								<span className="font-mono text-lg font-medium tabular-nums text-primary">
									+{compactCurrencyFormatter.format(computed.vsBanks)}
								</span>
								<Eyebrow as="span" size="sm">
									{labels.vsLabel}
								</Eyebrow>
							</div>
							<div className="flex items-baseline gap-1.5">
								<span className="font-mono text-lg font-medium tabular-nums text-foreground">
									{computed.vsBanksMultiple.toFixed(1)}x
								</span>
								<Eyebrow as="span" size="sm">
									{labels.vsLabel}
								</Eyebrow>
							</div>
							<div className="flex items-baseline gap-1.5">
								<span className="font-mono text-lg font-medium tabular-nums text-foreground">
									{animatedBtc.toFixed(4)}
								</span>
								<Eyebrow as="span" size="sm">
									{labels.earnedBtcLabel}
								</Eyebrow>
							</div>
						</div>
					</div>

					{/* Zone 3: Outcomes (full-width) */}
					<div className="mt-4 flex flex-col gap-4">
						<FinalBalances
							values={computed.values}
							ernValue={computed.values.ern}
							labels={labels}
						/>
						<div className="flex flex-col gap-2">
							<div className="flex flex-wrap items-baseline justify-between gap-4">
								<Eyebrow as="span" size="sm">
									{scenario.rangeLabel}
								</Eyebrow>
								<Eyebrow as="span" size="sm">
									{labels.btcExit}{" "}
									{currencyFormatter.format(scenario.exitPrice)}
								</Eyebrow>
							</div>
							{isMonthlyScenario ? (
								<Text
									size="sm"
									className="max-w-[720px] text-muted-foreground/80"
								>
									{labels.methodologyNote}
								</Text>
							) : null}
						</div>
					</div>
				</Tabs>
			</div>
		</section>
	);
}

export {
	type HorizonId as YieldSimulatorHorizonId,
	type LiveData as YieldSimulatorLiveData,
	type LiveGrowthSnapshot as YieldSimulatorLiveGrowthSnapshot,
	type LiveScenario as YieldSimulatorLiveScenario,
	type YieldSimulatorLabels,
	YieldSimulatorSection,
	type YieldSimulatorSectionProps,
};
