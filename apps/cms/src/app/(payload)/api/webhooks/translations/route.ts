import config from "@payload-config";
import { type NextRequest, NextResponse } from "next/server";
import { getPayload } from "payload";
import type { Config } from "@/payload-types";

// Valid locales for the CMS
type Locale = Config["locale"];

// Webhook payload schema
interface TranslationPayload {
	collection: string;
	documentId: string;
	translations: Array<{
		locale: string;
		fields: Record<string, unknown>;
	}>;
}

// Validate webhook secret using timing-safe comparison
function verifyWebhookSecret(authHeader: string | null): boolean {
	const secret = process.env.CMS_WEBHOOK_SECRET;

	if (!secret) {
		console.error("CMS_WEBHOOK_SECRET not configured");
		return false;
	}

	if (!authHeader) {
		return false;
	}

	const token = authHeader.replace(/^Bearer\s+/i, "");

	if (token.length !== secret.length) {
		return false;
	}

	let mismatch = 0;
	for (let i = 0; i < token.length; i++) {
		mismatch |= token.charCodeAt(i) ^ secret.charCodeAt(i);
	}

	return mismatch === 0;
}

// Parse nested field paths like "meta.title" into nested objects
function unflattenFields(
	fields: Record<string, unknown>,
): Record<string, unknown> {
	const result: Record<string, unknown> = {};

	for (const [key, value] of Object.entries(fields)) {
		const parts = key.split(".");

		if (parts.length === 1) {
			result[key] = value;
		} else {
			// Handle nested paths like "meta.title"
			let current = result;
			for (let i = 0; i < parts.length - 1; i++) {
				const part = parts[i];
				if (!(part in current) || typeof current[part] !== "object") {
					current[part] = {};
				}
				current = current[part] as Record<string, unknown>;
			}
			current[parts.at(-1)] = value;
		}
	}

	return result;
}

/**
 * POST /api/webhooks/translations
 *
 * Receives translated content from tools-api and updates
 * the document for each locale.
 */
export async function POST(request: NextRequest): Promise<NextResponse> {
	// Verify authentication
	const authHeader = request.headers.get("Authorization");
	if (!verifyWebhookSecret(authHeader)) {
		return NextResponse.json(
			{
				error: {
					code: "UNAUTHORIZED",
					message: "Invalid or missing webhook secret",
				},
			},
			{ status: 401 },
		);
	}

	let body: TranslationPayload;
	try {
		body = await request.json();
	} catch {
		return NextResponse.json(
			{ error: { code: "INVALID_JSON", message: "Invalid JSON body" } },
			{ status: 400 },
		);
	}

	// Basic validation
	if (
		!(body.collection && body.documentId && Array.isArray(body.translations))
	) {
		return NextResponse.json(
			{
				error: {
					code: "VALIDATION_ERROR",
					message:
						"Missing required fields: collection, documentId, translations",
				},
			},
			{ status: 400 },
		);
	}

	// Validate collection against allowlist
	const ALLOWED_COLLECTIONS = [
		"blog-posts",
		"pages",
		"legal-docs",
		"blog-categories",
		"media",
	] as const;
	type AllowedCollection = (typeof ALLOWED_COLLECTIONS)[number];

	if (!ALLOWED_COLLECTIONS.includes(body.collection as AllowedCollection)) {
		return NextResponse.json(
			{
				error: {
					code: "INVALID_COLLECTION",
					message: "Collection not allowed for translations",
				},
			},
			{ status: 400 },
		);
	}

	const payload = await getPayload({ config });
	const results: Array<{ locale: string; success: boolean; error?: string }> =
		[];
	const configuredLocales = payload.config.localization?.locales ?? [];
	const allowedLocales = new Set(
		configuredLocales.map((locale) =>
			typeof locale === "string" ? locale : locale.code,
		),
	);

	for (const translation of body.translations) {
		// Validate locale against allowed values
		if (!allowedLocales.has(translation.locale)) {
			results.push({
				locale: translation.locale,
				success: false,
				error: "Invalid locale",
			});
			continue;
		}

		try {
			// Unflatten nested field paths
			const data = unflattenFields(translation.fields);

			await payload.update({
				collection: body.collection as "blog-posts",
				id: body.documentId,
				locale: translation.locale as Locale,
				data,
				// Skip translation hook to prevent infinite loop, but allow other hooks (e.g. revalidation)
				context: { skipTranslation: true },
			});

			results.push({ locale: translation.locale, success: true });
			payload.logger.info(
				`Updated ${body.collection}/${body.documentId} for locale ${translation.locale}`,
			);
		} catch (error) {
			const errorMessage =
				error instanceof Error ? error.message : "Unknown error";
			results.push({
				locale: translation.locale,
				success: false,
				error: errorMessage,
			});
			payload.logger.error(
				`Failed to update ${body.collection}/${body.documentId} for locale ${translation.locale}: ${errorMessage}`,
			);
		}
	}

	const successCount = results.filter((r) => r.success).length;
	const failCount = results.filter((r) => !r.success).length;

	return NextResponse.json({
		data: {
			message: `Updated ${successCount} locales, ${failCount} failed`,
			collection: body.collection,
			documentId: body.documentId,
			results,
		},
	});
}
