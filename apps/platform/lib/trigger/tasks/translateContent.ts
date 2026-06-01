import type { createOpenRouter } from "@openrouter/ai-sdk-provider";
import { AbortTaskRunError, logger, task } from "@trigger.dev/sdk/v3";
import { generateText } from "ai";
import {
	LOCALE_ENGLISH_NAMES,
	SUPPORTED_LOCALES,
	type SupportedLocale,
} from "shared";
import { z } from "zod";
import { createOpenRouterClient } from "../lib/openrouter";

const CONTENT_TRANSLATION_MODEL =
	process.env.CMS_CONTENT_TRANSLATION_MODEL?.trim() ||
	"anthropic/claude-sonnet-4.6";
const CMS_WEBHOOK_TIMEOUT_MS = (() => {
	const raw = process.env.CMS_TRANSLATION_UPDATE_TIMEOUT_MS;
	if (!raw) {
		return 30_000;
	}
	const parsed = Number.parseInt(raw, 10);
	return Number.isFinite(parsed) && parsed > 0 ? parsed : 30_000;
})();

interface LexicalNode {
	type: string;
	version: number;
	children?: LexicalNode[];
	text?: string;
	[key: string]: unknown;
}

interface LexicalRoot {
	root: LexicalNode;
}

export function isLexicalContent(value: unknown): value is LexicalRoot {
	return (
		typeof value === "object" &&
		value !== null &&
		"root" in value &&
		typeof (value as LexicalRoot).root === "object" &&
		(value as LexicalRoot).root !== null &&
		"type" in (value as LexicalRoot).root
	);
}

function extractLexicalText(
	node: LexicalNode,
	path: string[] = [],
): Array<{ path: string[]; text: string }> {
	const texts: Array<{ path: string[]; text: string }> = [];

	if (
		node.type === "text" &&
		typeof node.text === "string" &&
		node.text.trim()
	) {
		texts.push({ path: [...path], text: node.text });
	}

	if (Array.isArray(node.children)) {
		node.children.forEach((child, index) => {
			const childTexts = extractLexicalText(child, [
				...path,
				"children",
				String(index),
			]);
			texts.push(...childTexts);
		});
	}

	return texts;
}

function applyLexicalTranslations(
	node: LexicalNode,
	translations: Map<string, string>,
	path: string[] = [],
): LexicalNode {
	const result = { ...node };

	if (node.type === "text" && typeof node.text === "string") {
		const pathKey = path.join(".");
		const translatedText = translations.get(pathKey);
		if (translatedText !== undefined) {
			result.text = translatedText;
		}
	}

	if (Array.isArray(node.children)) {
		result.children = node.children.map((child, index) =>
			applyLexicalTranslations(child, translations, [
				...path,
				"children",
				String(index),
			]),
		);
	}

	return result;
}

async function translateLexicalContent(
	openrouter: ReturnType<typeof createOpenRouter>,
	content: LexicalRoot,
	sourceLocale: SupportedLocale,
	targetLocale: SupportedLocale,
): Promise<LexicalRoot> {
	const textNodes = extractLexicalText(content.root);

	if (textNodes.length === 0) {
		return content;
	}

	const textsToTranslate: Record<string, string> = {};
	const passthrough = new Map<string, string>();

	for (const { path, text } of textNodes) {
		const pathKey = path.join(".");
		const trimmed = text.trim();
		if (
			/^[\w.+-]+@[\w.-]+\.\w+$/.test(trimmed) ||
			/^https?:\/\//.test(trimmed)
		) {
			passthrough.set(pathKey, text);
		} else {
			textsToTranslate[pathKey] = text;
		}
	}

	const translations = new Map<string, string>(passthrough);
	const keys = Object.keys(textsToTranslate);

	if (keys.length > 0) {
		const { text: rawResponse } = await generateText({
			model: openrouter(CONTENT_TRANSLATION_MODEL),
			system: `${getSystemPrompt(sourceLocale, targetLocale, "json")}\n\nYou will receive a JSON object where keys are path identifiers and values are text to translate. Return a JSON object with the SAME keys and translated values. Return ONLY the JSON object, no markdown code blocks.`,
			prompt: JSON.stringify(textsToTranslate),
			maxOutputTokens: 16384,
		});

		let parsed: Record<string, string> | null = null;
		try {
			let jsonText = rawResponse.trim();
			if (jsonText.startsWith("```")) {
				jsonText = jsonText
					.replace(/^```(?:json)?\n?/, "")
					.replace(/\n?```$/, "");
			}
			parsed = JSON.parse(jsonText);
		} catch {
			logger.warn(
				"Failed to parse translation response as JSON, using original texts",
			);
		}

		for (const key of keys) {
			const translated = parsed?.[key];
			if (typeof translated === "string" && translated.trim()) {
				translations.set(key, translated);
			} else {
				translations.set(key, textsToTranslate[key]);
			}
		}
	}

	return {
		root: applyLexicalTranslations(content.root, translations),
	};
}

async function translatePlainText(
	openrouter: ReturnType<typeof createOpenRouter>,
	text: string,
	sourceLocale: SupportedLocale,
	targetLocale: SupportedLocale,
): Promise<string> {
	const trimmed = text.trim();
	if (/^[\w.+-]+@[\w.-]+\.\w+$/.test(trimmed) || /^https?:\/\//.test(trimmed)) {
		return text;
	}

	const { text: translated } = await generateText({
		model: openrouter(CONTENT_TRANSLATION_MODEL),
		system: getSystemPrompt(sourceLocale, targetLocale),
		prompt: text,
		maxOutputTokens: 4096,
	});

	let result = translated?.trim();
	if (!result) {
		logger.warn(`Translation returned empty, falling back to original text`);
		return text;
	}

	const inputLooksJson = trimmed.startsWith("{") && trimmed.endsWith("}");
	if (!inputLooksJson && result.startsWith("{") && result.endsWith("}")) {
		try {
			const parsed = JSON.parse(result) as Record<string, unknown>;
			if (
				typeof parsed.translation === "string" &&
				Object.keys(parsed).length === 1
			) {
				result = parsed.translation;
			}
		} catch {
			// Not JSON, use as-is
		}
	}

	return result;
}

const contentValueSchema = z.union([
	z.string(),
	z
		.object({
			root: z
				.object({
					type: z.string(),
					version: z.number(),
				})
				.passthrough(),
		})
		.passthrough(),
]);

export const translateContentInputSchema = z
	.object({
		collection: z.string().describe("CMS collection name"),
		documentId: z.string().describe("Document ID in the CMS"),
		fields: z.array(z.string()).describe("Field names to translate"),
		sourceLocale: z.enum(SUPPORTED_LOCALES).default("en"),
		targetLocales: z
			.array(z.enum(SUPPORTED_LOCALES))
			.optional()
			.describe(
				"Specific locales to translate to, defaults to all non-source locales",
			),
		content: z
			.record(z.string(), contentValueSchema)
			.describe("Field name to content mapping (string or Lexical JSON)"),
		cmsWebhookUrl: z
			.string()
			.url()
			.optional()
			.describe("Webhook URL to notify CMS when complete"),
	})
	.transform((data) => ({
		...data,
		targetLocales: data.targetLocales?.filter((l) => l !== data.sourceLocale),
	}));

export type TranslateContentInput = z.infer<typeof translateContentInputSchema>;

export const translationResultSchema = z.object({
	locale: z.enum(SUPPORTED_LOCALES),
	translations: z.record(z.string(), contentValueSchema),
	success: z.boolean(),
	error: z.string().optional(),
});

export type TranslationResult = z.infer<typeof translationResultSchema>;
export type ContentValue = z.infer<typeof contentValueSchema>;

const getSystemPrompt = (
	sourceLocale: SupportedLocale,
	targetLocale: SupportedLocale,
	outputFormat: "text" | "json" = "text",
): string => `You are a translation engine. Translate the user's input from ${LOCALE_ENGLISH_NAMES[sourceLocale]} to ${LOCALE_ENGLISH_NAMES[targetLocale]}. ${
	outputFormat === "json"
		? "Return ONLY a JSON object with translated values, no markdown or extra keys."
		: "Return ONLY the translated text with no wrapping, no JSON, no explanation."
}

RULES:
- ${
	outputFormat === "json"
		? "Return ONLY a JSON object with the SAME keys and translated values — no markdown or extra keys"
		: "Return ONLY the translated text — no JSON objects, no keys, no wrapping"
}
- If the input is just an email address, URL, brand name, or code snippet, return it unchanged
- Preserve markdown/HTML formatting exactly as provided
- Do NOT translate: brand names, URLs, email addresses, code snippets, variable placeholders like {{variable}}
- Maintain SEO keywords naturally in the target language
- Keep technical terms consistent (use industry-standard translations)
- Maintain the same tone and style as the original
- For crypto/DeFi terms, use the most widely recognized translation in the target market
- If a term is commonly kept in English in the target market (e.g., "DeFi", "NFT", "wallet"), keep it in English
- NEVER add explanations, notes, questions, or meta-commentary`;

const createTranslationClient = () => {
	try {
		return createOpenRouterClient("Platform - Content Translations");
	} catch (error) {
		throw new AbortTaskRunError(
			error instanceof Error
				? error.message
				: "Failed to create OpenRouter client",
		);
	}
};

async function translateField(
	openrouter: ReturnType<typeof createOpenRouter>,
	_fieldName: string,
	content: ContentValue,
	sourceLocale: SupportedLocale,
	targetLocale: SupportedLocale,
): Promise<ContentValue> {
	if (isLexicalContent(content)) {
		const translated = await translateLexicalContent(
			openrouter,
			content,
			sourceLocale,
			targetLocale,
		);
		return translated as unknown as ContentValue;
	}

	return translatePlainText(
		openrouter,
		content as string,
		sourceLocale,
		targetLocale,
	);
}

function isRetryableError(error: unknown): boolean {
	if (error instanceof Error) {
		const message = error.message.toLowerCase();
		if (
			message.includes("rate limit") ||
			message.includes("429") ||
			message.includes("503") ||
			message.includes("timeout") ||
			message.includes("econnreset") ||
			message.includes("network")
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

async function translateToLocale(
	openrouter: ReturnType<typeof createOpenRouter>,
	content: Record<string, ContentValue>,
	sourceLocale: SupportedLocale,
	targetLocale: SupportedLocale,
): Promise<TranslationResult> {
	try {
		const translations: Record<string, ContentValue> = {};

		for (const [fieldName, fieldContent] of Object.entries(content)) {
			const isLexical = isLexicalContent(fieldContent);
			logger.info(
				`Translating field "${fieldName}" (${isLexical ? "Lexical" : "text"}) to ${LOCALE_ENGLISH_NAMES[targetLocale]}`,
			);
			translations[fieldName] = await translateField(
				openrouter,
				fieldName,
				fieldContent,
				sourceLocale,
				targetLocale,
			);
		}

		return {
			locale: targetLocale,
			translations,
			success: true,
		};
	} catch (error) {
		const errorMessage =
			error instanceof Error ? error.message : "Unknown error";
		const errorCause =
			error instanceof Error && error.cause
				? ` (cause: ${error.cause instanceof Error ? error.cause.message : String(error.cause)})`
				: "";
		logger.error(
			`Failed to translate to ${LOCALE_ENGLISH_NAMES[targetLocale]}: ${errorMessage}${errorCause}`,
		);

		if (!isRetryableError(error)) {
			throw new AbortTaskRunError(
				`Non-retryable error during translation: ${errorMessage}${errorCause}`,
			);
		}

		return {
			locale: targetLocale,
			translations: {},
			success: false,
			error: `${errorMessage}${errorCause}`,
		};
	}
}

async function updateCmsTranslations(
	webhookUrl: string,
	collection: string,
	documentId: string,
	results: TranslationResult[],
): Promise<void> {
	const successfulResults = results.filter((r) => r.success);

	if (successfulResults.length === 0) {
		logger.warn("No successful translations to send to CMS");
		return;
	}

	try {
		new URL(webhookUrl);
	} catch {
		throw new AbortTaskRunError(`Invalid CMS webhook URL: ${webhookUrl}`);
	}

	const payload = {
		collection,
		documentId,
		translations: successfulResults.map((r) => ({
			locale: r.locale,
			fields: r.translations,
		})),
	};

	const cmsWebhookSecret = process.env.CMS_WEBHOOK_SECRET;
	const controller = new AbortController();
	const timeout = setTimeout(() => controller.abort(), CMS_WEBHOOK_TIMEOUT_MS);

	let response: Response;
	try {
		response = await fetch(webhookUrl, {
			signal: controller.signal,
			method: "POST",
			headers: {
				"Content-Type": "application/json",
				...(cmsWebhookSecret && {
					Authorization: `Bearer ${cmsWebhookSecret}`,
				}),
			},
			body: JSON.stringify(payload),
		});
	} catch (error) {
		if (error instanceof Error && error.name === "AbortError") {
			throw new Error(`CMS update timed out after ${CMS_WEBHOOK_TIMEOUT_MS}ms`);
		}
		throw error;
	} finally {
		clearTimeout(timeout);
	}

	const responseText = await response.text().catch(() => "");

	if (!response.ok) {
		throw new Error(
			`CMS update failed: ${response.status} ${response.statusText}${responseText ? ` - ${responseText}` : ""}`,
		);
	}

	try {
		const body = JSON.parse(responseText);
		const results = body?.data?.results ?? [];
		const failed = results.filter((r: { success: boolean }) => !r.success);
		if (failed.length > 0) {
			throw new Error(
				`CMS rejected ${failed.length}/${results.length} locale payload(s)`,
			);
		}
	} catch (parseError) {
		if (
			parseError instanceof Error &&
			parseError.message.startsWith("CMS rejected")
		) {
			throw parseError;
		}
	}

	logger.info(
		`Successfully updated CMS with ${successfulResults.length} translations`,
	);
}

export const translateContent = task({
	id: "translate-content",
	maxDuration: 3600,
	retry: {
		maxAttempts: 3,
		minTimeoutInMs: 1000,
		maxTimeoutInMs: 10_000,
		factor: 2,
	},
	run: async (payload: TranslateContentInput) => {
		const validatedPayload = translateContentInputSchema.parse(payload);
		const {
			collection,
			documentId,
			sourceLocale,
			targetLocales,
			content,
			cmsWebhookUrl,
		} = validatedPayload;

		logger.info(`Starting translation for ${collection}/${documentId}`, {
			sourceLocale,
			fieldCount: Object.keys(content).length,
		});

		const localesToTranslate = (
			targetLocales ??
			SUPPORTED_LOCALES.filter((locale) => locale !== sourceLocale)
		).filter((locale) => locale !== sourceLocale);

		logger.info(
			`Translating to ${localesToTranslate.length} locales: ${localesToTranslate.join(", ")}`,
		);

		const openrouter = createTranslationClient();
		const results: TranslationResult[] = [];

		for (const locale of localesToTranslate) {
			logger.info(`Processing locale: ${LOCALE_ENGLISH_NAMES[locale]}`);
			const result = await translateToLocale(
				openrouter,
				content,
				sourceLocale,
				locale,
			);
			results.push(result);

			if (cmsWebhookUrl && result.success) {
				try {
					await updateCmsTranslations(cmsWebhookUrl, collection, documentId, [
						result,
					]);
					logger.info(
						`Persisted ${LOCALE_ENGLISH_NAMES[locale]} translation to CMS`,
					);
				} catch (error) {
					const msg = error instanceof Error ? error.message : String(error);
					logger.error(
						`Failed to persist ${LOCALE_ENGLISH_NAMES[locale]} to CMS: ${msg}`,
					);
					result.success = false;
					result.error = `CMS persistence failed: ${msg}`;
				}
			}
		}

		const successCount = results.filter((r) => r.success).length;
		const failCount = results.filter((r) => !r.success).length;

		logger.info(
			`Translation complete: ${successCount} succeeded, ${failCount} failed`,
		);

		return {
			collection,
			documentId,
			sourceLocale,
			results,
			summary: {
				total: results.length,
				succeeded: successCount,
				failed: failCount,
			},
		};
	},
});
