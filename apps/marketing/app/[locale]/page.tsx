import type {
	YieldSimulatorHorizonId,
	YieldSimulatorLiveData,
	YieldSimulatorLiveScenario,
} from "@ui/components/marketing/yield-simulator-section";
import { getLocale, getTranslations } from "next-intl/server";
import HomeContent from "@/components/pages/home-content";
import { getBlogPosts } from "@/lib/cms/client";
import { toNewsPost } from "@/lib/cms/mappers";
import type { Locale as CmsLocale } from "@/lib/cms/types";
import {
	getLanguageTag,
	getLocalizedHomePath,
	getLocalizedNewsArticlePath,
	resolveLocale,
} from "@/lib/i18n";
import { assertJsonResponse, geoBypassHeader } from "@/lib/platform";
import {
	createGraph,
	generateFAQ,
	generateFinancialProduct,
	generateHowTo,
	generateWebPage,
	getOrganization,
	getWebSite,
	JsonLd,
} from "@/lib/structured-data";

const YIELD_SIMULATOR_API_BASE = "https://use.ern.app/api/public/v1";
const YIELD_SIMULATOR_VAULT_SLUG = "v1-ern-usdc";
const YIELD_SIMULATOR_BASE_DEPOSIT = 10_000;

type GrowthCurveResponse = {
	granularity?: "year" | "month";
	exit_price: number;
	cumulative_growth: Array<{
		year?: number;
		month?: string;
		portfolio_value: number;
		return_pct: number;
		counterparty_accumulated: number;
	}>;
};

type RawErnScenario = {
	rangeLabel: string;
	exitPrice: number;
	growth: Array<{
		label: string;
		ern: number;
		returnPct: number;
		btcAccumulated: number;
	}>;
};

const yieldSimulatorHorizonConfig: Array<{
	id: YieldSimulatorHorizonId;
	lookbackYears: number;
	rangeLabel: string;
	fallbackReturns: {
		bankDeposits: number;
		tBills: number;
		defiMoneyMarkets: number;
	};
}> = [
	{
		id: "2023-2026",
		lookbackYears: 3,
		rangeLabel: "Historical 3-year outcome",
		fallbackReturns: {
			bankDeposits: 2.65,
			tBills: 8.59,
			defiMoneyMarkets: 14.61,
		},
	},
	{
		id: "2021-2026",
		lookbackYears: 5,
		rangeLabel: "Historical 5-year outcome",
		fallbackReturns: {
			bankDeposits: 3.35,
			tBills: 10.95,
			defiMoneyMarkets: 25.05,
		},
	},
	{
		id: "2016-2026",
		lookbackYears: 10,
		rangeLabel: "Historical 10-year outcome",
		fallbackReturns: {
			bankDeposits: 6.43,
			tBills: 28.12,
			defiMoneyMarkets: 55,
		},
	},
];

const FRED_GRAPH_BASE = "https://fred.stlouisfed.org/graph/fredgraph.csv";
const FRED_BANK_SERIES_IDS = ["SAVNRNJ", "SNDR"] as const;
const FRED_TREASURY_SERIES_ID = "TB3MS";

type FredMonthMap = Map<string, number>;

function formatDate(date: Date) {
	return date.toISOString().slice(0, 10);
}

function getPreviousMonthEnd() {
	const now = new Date();
	return new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), 0));
}

function parseFredCsv(csv: string) {
	return csv
		.trim()
		.split("\n")
		.slice(1)
		.flatMap((line) => {
			const [date, value] = line.trim().split(",");

			if (!date || !value || value === ".") {
				return [];
			}

			const numericValue = Number(value);

			if (!Number.isFinite(numericValue)) {
				return [];
			}

			return [{ date, value: numericValue }];
		});
}

function toMonthMap(rows: Array<{ date: string; value: number }>) {
	const map = new Map<string, number>();

	for (const row of rows) {
		map.set(row.date.slice(0, 7), row.value);
	}

	return map;
}

async function fetchFredSeries(
	seriesId: string,
	startDate: string,
	endDate: string,
): Promise<FredMonthMap> {
	const params = new URLSearchParams({
		id: seriesId,
		cosd: startDate,
		coed: endDate,
	});
	const response = await fetch(`${FRED_GRAPH_BASE}?${params.toString()}`, {
		next: { revalidate: 86400 },
	});

	if (!response.ok) {
		throw new Error(`FRED fetch failed for ${seriesId}: ${response.status}`);
	}

	return toMonthMap(parseFredCsv(await response.text()));
}

function buildModeledSeries(months: string[], finalReturnPct: number) {
	if (months.length === 0) {
		return [];
	}

	if (months.length === 1) {
		return [YIELD_SIMULATOR_BASE_DEPOSIT];
	}

	const finalMultiplier = 1 + finalReturnPct / 100;
	const monthlyMultiplier = finalMultiplier ** (1 / (months.length - 1));

	return months.map((_, index) =>
		Math.round(YIELD_SIMULATOR_BASE_DEPOSIT * monthlyMultiplier ** index),
	);
}

function buildCompoundedSeries(months: string[], rates: FredMonthMap) {
	if (months.length === 0) {
		return [];
	}

	const values = [YIELD_SIMULATOR_BASE_DEPOSIT];
	let currentValue = YIELD_SIMULATOR_BASE_DEPOSIT;

	for (const month of months.slice(1)) {
		const annualRate = rates.get(month);

		if (typeof annualRate !== "number") {
			return null;
		}

		currentValue *= 1 + annualRate / 100 / 12;
		values.push(Math.round(currentValue));
	}

	return values;
}

function getMapLastMonth(map: FredMonthMap) {
	return Array.from(map.keys()).at(-1);
}

async function fetchYieldSimulatorData(): Promise<
	YieldSimulatorLiveData | undefined
> {
	const referenceDate = formatDate(getPreviousMonthEnd());
	const ernResponses = await Promise.allSettled(
		yieldSimulatorHorizonConfig.map(async (config) => {
			const params = new URLSearchParams({
				lookback_years: String(config.lookbackYears),
				initial_deposit: String(YIELD_SIMULATOR_BASE_DEPOSIT),
				reference_date: referenceDate,
				granularity: "month",
			});
			const response = await fetch(
				`${YIELD_SIMULATOR_API_BASE}/vaults/${YIELD_SIMULATOR_VAULT_SLUG}/growth_curve?${params.toString()}`,
				{
					cache: "no-store",
					headers: geoBypassHeader(),
					signal: AbortSignal.timeout(8_000),
				},
			);

			if (!response.ok) {
				throw new Error(
					`Yield simulator fetch failed for ${config.id}: ${response.status}`,
				);
			}

			assertJsonResponse(response, `yield simulator ${config.id}`);

			const data = (await response.json()) as GrowthCurveResponse;
			const growth = data.cumulative_growth.flatMap((point) => {
				if (!point.month) {
					return [];
				}

				return [
					{
						label: point.month,
						ern: Math.round(point.portfolio_value),
						returnPct: point.return_pct,
						btcAccumulated: point.counterparty_accumulated,
					},
				];
			});
			const latestPoint = growth.at(-1);

			if (!latestPoint) {
				throw new Error(
					`Yield simulator response missing growth data for ${config.id}`,
				);
			}

			const scenario: RawErnScenario = {
				rangeLabel: config.rangeLabel,
				exitPrice: data.exit_price,
				growth,
			};

			return [config.id, scenario] as const;
		}),
	);

	const fulfilledErnResponses = ernResponses.flatMap((result) =>
		result.status === "fulfilled"
			? [
					{
						id: result.value[0],
						scenario: result.value[1],
					},
				]
			: [],
	);

	for (const [index, result] of ernResponses.entries()) {
		if (result.status === "rejected") {
			console.warn(
				`Yield simulator API request failed for ${yieldSimulatorHorizonConfig[index]?.id ?? "unknown horizon"}`,
				result.reason,
			);
		}
	}

	if (fulfilledErnResponses.length === 0) {
		console.warn("Yield simulator API failed for all horizons");
		return undefined;
	}

	const earliestMonth =
		fulfilledErnResponses
			.flatMap((entry) => entry.scenario.growth.map((point) => point.label))
			.sort()[0] ?? referenceDate.slice(0, 7);
	const fredStartDate = `${earliestMonth}-01`;

	const [legacyBankRates, currentBankRates, treasuryRates] =
		await Promise.allSettled([
			fetchFredSeries(FRED_BANK_SERIES_IDS[0], fredStartDate, referenceDate),
			fetchFredSeries(FRED_BANK_SERIES_IDS[1], fredStartDate, referenceDate),
			fetchFredSeries(FRED_TREASURY_SERIES_ID, fredStartDate, referenceDate),
		]);

	const bankRateMap = new Map<string, number>();

	if (legacyBankRates.status === "fulfilled") {
		for (const [month, rate] of legacyBankRates.value) {
			bankRateMap.set(month, rate);
		}
	}

	if (currentBankRates.status === "fulfilled") {
		for (const [month, rate] of currentBankRates.value) {
			bankRateMap.set(month, rate);
		}
	} else {
		console.warn(
			`FRED series fetch failed for ${FRED_BANK_SERIES_IDS[1]}`,
			currentBankRates.reason,
		);
	}

	const treasuryRateMap =
		treasuryRates.status === "fulfilled" ? treasuryRates.value : new Map();

	if (legacyBankRates.status !== "fulfilled") {
		console.warn(
			`FRED series fetch failed for ${FRED_BANK_SERIES_IDS[0]}`,
			legacyBankRates.reason,
		);
	}

	if (treasuryRates.status !== "fulfilled") {
		console.warn(
			`FRED series fetch failed for ${FRED_TREASURY_SERIES_ID}`,
			treasuryRates.reason,
		);
	}

	const bankLastMonth = getMapLastMonth(bankRateMap);
	const treasuryLastMonth = getMapLastMonth(treasuryRateMap);

	const liveDataEntries = fulfilledErnResponses.flatMap(({ id, scenario }) => {
		const config = yieldSimulatorHorizonConfig.find(
			(candidate) => candidate.id === id,
		);

		if (!config || scenario.growth.length === 0) {
			return [];
		}

		const ernMonths = scenario.growth.map((point) => point.label);
		const commonEndMonth = [ernMonths.at(-1), bankLastMonth, treasuryLastMonth]
			.filter((month): month is string => Boolean(month))
			.sort()[0];
		const visibleMonths = commonEndMonth
			? ernMonths.filter((month) => month <= commonEndMonth)
			: ernMonths;
		const visibleGrowth = scenario.growth.filter((point) =>
			visibleMonths.includes(point.label),
		);
		const latestPoint = visibleGrowth.at(-1);

		if (!latestPoint) {
			return [];
		}

		const bankSeries =
			buildCompoundedSeries(visibleMonths, bankRateMap) ??
			buildModeledSeries(visibleMonths, config.fallbackReturns.bankDeposits);
		const treasurySeries =
			buildCompoundedSeries(visibleMonths, treasuryRateMap) ??
			buildModeledSeries(visibleMonths, config.fallbackReturns.tBills);
		const aaveSeries = buildModeledSeries(
			visibleMonths,
			config.fallbackReturns.defiMoneyMarkets,
		);

		const monthlyScenario: YieldSimulatorLiveScenario = {
			rangeLabel: scenario.rangeLabel,
			returnPct: latestPoint.returnPct,
			btcAccumulated: latestPoint.btcAccumulated,
			exitPrice: scenario.exitPrice,
			growth: visibleGrowth.map((point, index) => ({
				label: point.label,
				ern: index === 0 ? YIELD_SIMULATOR_BASE_DEPOSIT : point.ern,
				bankDeposits: bankSeries[index] ?? null,
				tBills: treasurySeries[index] ?? null,
				defiMoneyMarkets: aaveSeries[index] ?? null,
			})),
		};

		return [[id, monthlyScenario] as const];
	});

	return liveDataEntries.length > 0
		? Object.fromEntries(liveDataEntries)
		: undefined;
}

export default async function Home() {
	const locale = resolveLocale(await getLocale());
	const t = await getTranslations({ locale });
	const localizedHomePath = getLocalizedHomePath(locale);
	const languageTag = getLanguageTag(locale);
	const yieldSimulatorData = await fetchYieldSimulatorData();

	const newsPosts = await getBlogPosts({
		locale: locale as CmsLocale,
		limit: 5,
	})
		.then((result) =>
			result.docs.map((post) =>
				toNewsPost(
					post,
					getLocalizedNewsArticlePath(post.slug, locale as CmsLocale),
					{ ctaLabel: t("pages_news_read_article") },
				),
			),
		)
		.catch((error) => {
			console.warn("Failed to fetch blog posts for marketing home page", error);
			return [];
		});

	const faqItems = [
		{
			question: t("components_faq_items_1_question"),
			answer: t("components_faq_items_1_answer"),
		},
		{
			question: t("components_faq_items_2_question"),
			answer: t("components_faq_items_2_answer"),
		},
		{
			question: t("components_faq_items_3_question"),
			answer: t("components_faq_items_3_answer"),
		},
		{
			question: t("components_faq_items_4_question"),
			answer: t("components_faq_items_4_answer"),
		},
		{
			question: t("components_faq_items_5_question"),
			answer: t("components_faq_items_5_answer"),
		},
		{
			question: t("components_faq_items_6_question"),
			answer: t("components_faq_items_6_answer"),
		},
	];

	const howToSteps = [
		{
			name: t("components_how_it_works_step1_title"),
			text: t("components_how_it_works_step1_description"),
		},
		{
			name: t("components_how_it_works_step2_title"),
			text: t("components_how_it_works_step2_description"),
		},
		{
			name: t("components_how_it_works_step3_title"),
			text: t("components_how_it_works_step3_description"),
		},
	];

	const structuredData = createGraph(
		getOrganization(),
		getWebSite(),
		generateWebPage(
			localizedHomePath,
			`${t("brand_tagline")} – ${t("brand_name")}`,
			t("brand_description"),
			languageTag,
		),
		generateFAQ(faqItems),
		generateHowTo(
			t("pages_home_how_to_earn_bitcoin"),
			t("brand_description"),
			howToSteps,
		),
		generateFinancialProduct(),
	);

	return (
		<main>
			<JsonLd data={structuredData} />
			<HomeContent
				yieldSimulatorData={yieldSimulatorData}
				newsPosts={newsPosts}
			/>
		</main>
	);
}
