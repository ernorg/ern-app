import { AbortTaskRunError, logger, task } from "@trigger.dev/sdk/v3";
import { generateText } from "ai";
import {
	LOCALE_ENGLISH_NAMES,
	SUPPORTED_LOCALES,
	type SupportedLocale,
} from "shared";
import { z } from "zod";
import { createOpenRouterClient } from "../lib/openrouter";

type TranslationChange = {
	key: string;
	locale: string;
	value: string;
};

async function postUpsertToPlatform(
	changes: TranslationChange[],
): Promise<void> {
	const platformUrl = process.env.PLATFORM_URL;
	const jobsSecret = process.env.TOOLS_API_JOBS_SECRET;

	if (!platformUrl || !jobsSecret) {
		throw new AbortTaskRunError(
			"PLATFORM_URL or TOOLS_API_JOBS_SECRET is not configured; cannot persist translations",
		);
	}

	const url = `${platformUrl.replace(/\/+$/, "")}/api/internal/translations/upsert`;
	const response = await fetch(url, {
		method: "POST",
		headers: {
			"Content-Type": "application/json",
			Authorization: `Bearer ${jobsSecret}`,
		},
		body: JSON.stringify({
			changes,
			updatedBy: "trigger:translate-messages",
		}),
		signal: AbortSignal.timeout(30_000),
	});

	if (!response.ok) {
		const body = await response.text().catch(() => "");
		throw new Error(
			`Platform upsert callback failed: ${response.status} ${body}`.slice(
				0,
				500,
			),
		);
	}
}

const MAX_TOTAL_TRANSLATIONS = (() => {
	const raw = process.env.TRANSLATIONS_MAX_TOTAL_TRANSLATIONS;
	if (!raw) {
		return 2000;
	}
	const parsed = Number.parseInt(raw, 10);
	return Number.isFinite(parsed) && parsed > 0 ? parsed : 2000;
})();

const messageRecordSchema = z
	.record(z.string().min(1).max(500), z.string().max(20_000))
	.refine((value) => Object.keys(value).length > 0, {
		message: "At least one message key is required",
	})
	.refine((value) => Object.keys(value).length <= 500, {
		message: "Maximum of 500 message keys per translation task",
	});

export const translateMessagesInputSchema = z
	.object({
		sourceLocale: z.enum(SUPPORTED_LOCALES).default("en"),
		targetLocales: z.array(z.enum(SUPPORTED_LOCALES)).optional(),
		messages: messageRecordSchema,
	})
	.superRefine((value, ctx) => {
		if (value.targetLocales?.some((locale) => locale === value.sourceLocale)) {
			ctx.addIssue({
				code: z.ZodIssueCode.custom,
				message: "targetLocales must not include sourceLocale",
				path: ["targetLocales"],
			});
		}

		const effectiveTargetLocales =
			value.targetLocales ??
			SUPPORTED_LOCALES.filter((locale) => locale !== value.sourceLocale);
		const totalTranslations =
			Object.keys(value.messages).length * effectiveTargetLocales.length;
		if (totalTranslations > MAX_TOTAL_TRANSLATIONS) {
			ctx.addIssue({
				code: z.ZodIssueCode.custom,
				message: `Too many translations requested (keys × locales = ${totalTranslations}). Limit is ${MAX_TOTAL_TRANSLATIONS}. Split into multiple requests.`,
				path: ["messages"],
			});
		}
	});

export type TranslateMessagesInput = z.infer<
	typeof translateMessagesInputSchema
>;

export const translateMessagesLocaleResultSchema = z.object({
	locale: z.enum(SUPPORTED_LOCALES),
	translations: z.record(z.string(), z.string()),
	success: z.boolean(),
	error: z.string().optional(),
});

export type TranslateMessagesLocaleResult = z.infer<
	typeof translateMessagesLocaleResultSchema
>;

const REGIONAL_HINTS: Partial<Record<SupportedLocale, string>> = {
	"pt-pt":
		"Use European Portuguese (Portugal). Use 'tu' forms, mesoclisis where appropriate, and vocabulary typical of Portugal (e.g. 'telemóvel' not 'celular', 'ecrã' not 'tela').",
	"pt-br":
		"Use Brazilian Portuguese. Use 'você' forms and vocabulary typical of Brazil (e.g. 'celular' not 'telemóvel', 'tela' not 'ecrã').",
};

function getBatchSystemPrompt(
	sourceLocale: SupportedLocale,
	targetLocale: SupportedLocale,
): string {
	const regionalHint = REGIONAL_HINTS[targetLocale]
		? `\n- IMPORTANT: ${REGIONAL_HINTS[targetLocale]}`
		: "";

	return `You are an expert product localization translator.

Translate all values in the JSON object from ${LOCALE_ENGLISH_NAMES[sourceLocale]} to ${LOCALE_ENGLISH_NAMES[targetLocale]}.

Rules:
- Return ONLY a valid JSON object with the same keys and translated values.
- Keep meaning, tone, and intent equivalent to the source.
- Preserve placeholders exactly (examples: {year}, {count}, {{name}}, %s, :id).
- Preserve markdown, HTML tags, URLs, emojis, and punctuation.
- Do not translate brand names (e.g. "Ern", "Aave", "Bitcoin", "USDC", "USDT") unless they are clearly generic nouns.
- Keep whitespace and line breaks meaningful to UI rendering.
- If source text is already appropriate in the target language, keep it unchanged.
- Do NOT wrap the response in markdown code blocks. Return raw JSON only.${regionalHint}
`;
}

function isRetryableError(error: unknown): boolean {
	if (error instanceof Error) {
		const message = error.message.toLowerCase();
		if (
			message.includes("rate limit") ||
			message.includes("429") ||
			message.includes("503") ||
			message.includes("timeout") ||
			message.includes("network") ||
			message.includes("econnreset")
		) {
			return true;
		}

		if (
			message.includes("401") ||
			message.includes("403") ||
			message.includes("invalid api key") ||
			message.includes("authentication")
		) {
			return false;
		}
	}

	return true;
}

function createTranslationClient() {
	try {
		return createOpenRouterClient("Platform - Message Translations");
	} catch (error) {
		throw new AbortTaskRunError(
			error instanceof Error
				? error.message
				: "Failed to initialize translation client",
		);
	}
}

function parseJsonResponse(
	text: string,
	expectedKeys: string[],
): Record<string, string> {
	let jsonText = text.trim();
	if (jsonText.startsWith("```")) {
		jsonText = jsonText.replace(/^```(?:json)?\n?/, "").replace(/\n?```$/, "");
	}
	const parsed = JSON.parse(jsonText) as Record<string, unknown>;

	const expectedSet = new Set(expectedKeys);
	const parsedKeys = new Set(Object.keys(parsed));

	for (const key of parsedKeys) {
		if (typeof parsed[key] !== "string") {
			throw new Error(
				`Model returned non-string value for key "${key}": ${typeof parsed[key]}`,
			);
		}
	}

	const extra = [...parsedKeys].filter((k) => !expectedSet.has(k));
	if (extra.length > 0) {
		logger.warn(
			`Model returned ${extra.length} unexpected keys: ${extra.slice(0, 5).join(", ")}${extra.length > 5 ? "..." : ""}`,
		);
	}

	const result: Record<string, string> = {};
	for (const key of expectedKeys) {
		if (typeof parsed[key] === "string") {
			result[key] = parsed[key] as string;
		}
	}

	return result;
}

async function translateLocaleMessages(
	openrouter: ReturnType<typeof createTranslationClient>,
	args: {
		messages: Record<string, string>;
		sourceLocale: SupportedLocale;
		targetLocale: SupportedLocale;
	},
): Promise<TranslateMessagesLocaleResult> {
	const sourceKeys = Object.keys(args.messages);

	try {
		logger.info(
			`Translating ${sourceKeys.length} keys to ${LOCALE_ENGLISH_NAMES[args.targetLocale]} (batch)`,
		);

		const { text } = await generateText({
			model: openrouter("google/gemini-2.5-flash-lite"),
			system: getBatchSystemPrompt(args.sourceLocale, args.targetLocale),
			prompt: JSON.stringify(args.messages, null, 2),
			maxOutputTokens: 16384,
		});

		const translations = parseJsonResponse(text, sourceKeys);

		const missing = sourceKeys.filter((k) => !(k in translations));
		if (missing.length > 0) {
			logger.warn(
				`${missing.length} keys missing from ${LOCALE_ENGLISH_NAMES[args.targetLocale]} response: ${missing.slice(0, 5).join(", ")}${missing.length > 5 ? "..." : ""}`,
			);
		}

		return {
			locale: args.targetLocale,
			translations,
			success: true,
		};
	} catch (error) {
		const message = error instanceof Error ? error.message : "Unknown error";
		logger.error(
			`Failed translating locale ${LOCALE_ENGLISH_NAMES[args.targetLocale]}: ${message}`,
		);

		if (!isRetryableError(error)) {
			throw new AbortTaskRunError(
				`Non-retryable translation error: ${message}`,
			);
		}

		return {
			locale: args.targetLocale,
			translations: {},
			success: false,
			error: message,
		};
	}
}

export const translateMessages = task({
	id: "translate-messages",
	maxDuration: 300,
	retry: {
		maxAttempts: 3,
		minTimeoutInMs: 1000,
		maxTimeoutInMs: 10_000,
		factor: 2,
	},
	run: async (payload: TranslateMessagesInput) => {
		const validated = translateMessagesInputSchema.parse(payload);
		const { sourceLocale, messages } = validated;

		const targetLocales =
			validated.targetLocales ??
			SUPPORTED_LOCALES.filter((locale) => locale !== sourceLocale);

		logger.info("Starting batch translation task", {
			sourceLocale,
			targetLocaleCount: targetLocales.length,
			keyCount: Object.keys(messages).length,
		});

		const openrouter = createTranslationClient();
		const results: TranslateMessagesLocaleResult[] = [];

		for (const targetLocale of targetLocales) {
			const result = await translateLocaleMessages(openrouter, {
				messages,
				sourceLocale,
				targetLocale,
			});
			results.push(result);
		}

		const succeeded = results.filter((item) => item.success).length;
		const failed = results.filter((item) => !item.success).length;
		const saveableResults = results.filter(
			(result) => Object.keys(result.translations).length > 0,
		);
		const savedTranslations = Object.fromEntries(
			saveableResults.map((result) => [result.locale, result.translations]),
		) as Partial<Record<SupportedLocale, Record<string, string>>>;
		const savedLocales = [
			...new Set(saveableResults.map((result) => result.locale)),
		];
		let savedCount = 0;

		if (saveableResults.length > 0) {
			const allChanges: TranslationChange[] = saveableResults.flatMap(
				(result) =>
					Object.entries(result.translations).map(([key, value]) => ({
						key,
						locale: result.locale,
						value,
					})),
			);

			if (allChanges.length > 0) {
				await postUpsertToPlatform(allChanges);
				savedCount = allChanges.length;
			}
		}

		return {
			sourceLocale,
			targetLocales,
			results,
			saved: {
				total: savedCount,
				locales: savedLocales,
				translations: savedTranslations,
			},
			summary: {
				total: results.length,
				succeeded,
				failed,
				keysTranslated: Object.keys(messages).length,
			},
		};
	},
});
