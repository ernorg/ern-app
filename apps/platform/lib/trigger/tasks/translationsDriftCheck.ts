import { logger, runs, schedules } from "@trigger.dev/sdk/v3";
import { SUPPORTED_LOCALES, type SupportedLocale } from "shared";

const SOURCE_LOCALE = "en";
const SOURCE_MESSAGES_URL =
	"https://raw.githubusercontent.com/ernorg/monorepo/main/apps/marketing/messages/en.json";
const FAILED_RUN_STATUSES = [
	"FAILED",
	"CRASHED",
	"SYSTEM_FAILURE",
	"TIMED_OUT",
] as const;

type FailedRunStatus = (typeof FAILED_RUN_STATUSES)[number];

function isFailedRunStatus(status: string): status is FailedRunStatus {
	return FAILED_RUN_STATUSES.includes(status as FailedRunStatus);
}

function toStringRecord(value: unknown): Record<string, string> {
	if (!value || typeof value !== "object" || Array.isArray(value)) {
		throw new Error("Expected en.json to be a JSON object");
	}

	return Object.fromEntries(
		Object.entries(value).filter(
			(entry): entry is [string, string] => typeof entry[1] === "string",
		),
	);
}

async function fetchPlatformMessages(
	locale: SupportedLocale,
): Promise<Record<string, string>> {
	const platformUrl = process.env.PLATFORM_URL;
	const jobsSecret = process.env.TOOLS_API_JOBS_SECRET;
	if (!platformUrl || !jobsSecret) {
		throw new Error("PLATFORM_URL or TOOLS_API_JOBS_SECRET is not configured");
	}

	const url = `${platformUrl.replace(/\/+$/, "")}/api/internal/translations?locale=${encodeURIComponent(locale)}`;
	const response = await fetch(url, {
		headers: {
			Accept: "application/json",
			Authorization: `Bearer ${jobsSecret}`,
		},
		signal: AbortSignal.timeout(15_000),
	});

	if (!response.ok) {
		throw new Error(
			`Failed to fetch platform translations for ${locale}: ${response.status} ${response.statusText}`,
		);
	}

	const payload = (await response.json()) as {
		data?: { messages?: unknown };
	};

	const messages = payload.data?.messages;
	if (!messages || typeof messages !== "object" || Array.isArray(messages)) {
		throw new Error(
			`Invalid translations payload from platform for locale ${locale}`,
		);
	}

	for (const [key, value] of Object.entries(
		messages as Record<string, unknown>,
	)) {
		if (typeof value !== "string") {
			throw new Error(
				`Invalid translations payload from platform for locale ${locale}: key "${key}" has type ${typeof value}, expected string`,
			);
		}
	}

	return messages as Record<string, string>;
}

export const translationsDriftCheck = schedules.task({
	id: "translations-drift-check",
	cron: {
		pattern: "0 6 * * *",
		environments: ["PRODUCTION"],
	},
	maxDuration: 120,
	retry: {
		maxAttempts: 2,
	},
	run: async () => {
		const response = await fetch(SOURCE_MESSAGES_URL, {
			signal: AbortSignal.timeout(10_000),
		});
		if (!response.ok) {
			throw new Error(
				`Failed to fetch source en.json (${response.status} ${response.statusText})`,
			);
		}

		const sourceMessages = toStringRecord(await response.json());
		const sourceEntries = Object.entries(sourceMessages);
		const sourceKeys = sourceEntries.map(([key]) => key);
		const sourceKeysSet = new Set(sourceKeys);

		const platformMessagesEntries = await Promise.all(
			SUPPORTED_LOCALES.map(
				async (locale) =>
					[locale, await fetchPlatformMessages(locale)] as const,
			),
		);
		const platformMessagesByLocale = new Map<
			SupportedLocale,
			Record<string, string>
		>(platformMessagesEntries);

		const dbEnMessages = new Map(
			Object.entries(platformMessagesByLocale.get(SOURCE_LOCALE) ?? {}),
		);
		const dbEnKeys = Array.from(dbEnMessages.keys());

		const driftMissingKeys = sourceKeys.filter((key) => !dbEnMessages.has(key));
		const driftOrphanedKeys = dbEnKeys.filter((key) => !sourceKeysSet.has(key));
		const driftStaleKeys = sourceEntries
			.filter(([key, sourceValue]) => dbEnMessages.get(key) !== sourceValue)
			.map(([key]) => key)
			.filter((key) => dbEnMessages.has(key));

		const driftSummary = {
			sourceLocale: SOURCE_LOCALE,
			sourceKeyCount: sourceKeys.length,
			dbEnKeyCount: dbEnMessages.size,
			missingCount: driftMissingKeys.length,
			orphanedCount: driftOrphanedKeys.length,
			staleCount: driftStaleKeys.length,
			missingSample: driftMissingKeys.slice(0, 20),
			orphanedSample: driftOrphanedKeys.slice(0, 20),
			staleSample: driftStaleKeys.slice(0, 20),
		};

		if (
			driftMissingKeys.length > 0 ||
			driftOrphanedKeys.length > 0 ||
			driftStaleKeys.length > 0
		) {
			logger.warn("Translations drift detected", driftSummary);
		} else {
			logger.info("No translations drift detected", driftSummary);
		}

		const runWindowEnd = new Date();
		const runWindowStart = new Date(
			runWindowEnd.getTime() - 24 * 60 * 60 * 1000,
		);
		const failedRunCounts: Record<FailedRunStatus, number> = {
			FAILED: 0,
			CRASHED: 0,
			SYSTEM_FAILURE: 0,
			TIMED_OUT: 0,
		};
		let totalTranslateRuns = 0;
		let failedTranslateRuns = 0;

		for await (const run of runs.list({
			limit: 100,
			taskIdentifier: "translate-messages",
			from: runWindowStart,
			to: runWindowEnd,
		})) {
			totalTranslateRuns += 1;
			if (isFailedRunStatus(run.status)) {
				failedTranslateRuns += 1;
				failedRunCounts[run.status] += 1;
			}
		}

		const failedRunsSummary = {
			taskIdentifier: "translate-messages",
			windowStart: runWindowStart.toISOString(),
			windowEnd: runWindowEnd.toISOString(),
			totalRuns: totalTranslateRuns,
			failedRuns: failedTranslateRuns,
			failedByStatus: failedRunCounts,
		};

		if (failedTranslateRuns > 0) {
			logger.warn("Failed translate-messages runs detected", failedRunsSummary);
		} else {
			logger.info(
				"No failed translate-messages runs detected",
				failedRunsSummary,
			);
		}

		const nonSourceLocales = SUPPORTED_LOCALES.filter(
			(locale) => locale !== SOURCE_LOCALE,
		);

		const localeCoverage = [];

		for (const locale of nonSourceLocales) {
			const localeMessages = platformMessagesByLocale.get(locale) ?? {};
			let missingCount = 0;
			for (const key of sourceKeys) {
				const value = localeMessages[key];
				if (value === undefined || value.trim().length === 0) {
					missingCount += 1;
				}
			}

			const translatedCount = sourceKeys.length - missingCount;
			const coveragePercent =
				sourceKeys.length === 0
					? 100
					: Number(((translatedCount / sourceKeys.length) * 100).toFixed(2));

			const localeSummary = {
				locale,
				sourceKeyCount: sourceKeys.length,
				missingCount,
				translatedCount,
				coveragePercent,
			};

			localeCoverage.push(localeSummary);

			if (missingCount > 0) {
				logger.warn("Locale has missing translations", localeSummary);
			} else {
				logger.info("Locale translation coverage is complete", localeSummary);
			}
		}

		return {
			checkedAt: new Date().toISOString(),
			source: {
				locale: SOURCE_LOCALE,
				url: SOURCE_MESSAGES_URL,
				keyCount: sourceKeys.length,
			},
			drift: {
				missingKeys: driftMissingKeys,
				orphanedKeys: driftOrphanedKeys,
				staleKeys: driftStaleKeys,
				missingCount: driftMissingKeys.length,
				orphanedCount: driftOrphanedKeys.length,
				staleCount: driftStaleKeys.length,
			},
			failedSyncMonitoring: failedRunsSummary,
			localeCoverage,
		};
	},
});
