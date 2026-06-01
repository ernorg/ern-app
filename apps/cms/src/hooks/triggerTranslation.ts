import type { CollectionAfterChangeHook } from "payload";

interface TranslationHookConfig {
	/** The collection slug (e.g., "blog-posts", "legal-docs") */
	collection: string;
	/** Field names to translate. Supports dot notation for nested fields (e.g., "meta.title") */
	translatableFields: string[];
	/** Whether the collection uses Payload drafts/versioning. Affects trigger logic. */
	usesDrafts: boolean;
	/**
	 * The status field name. Payload uses `_status` for versioned collections
	 * and `status` for custom status fields without versioning.
	 */
	statusField?: string;
}

/**
 * Get a nested field value from a document using dot notation.
 */
function getNestedField(obj: Record<string, unknown>, path: string): unknown {
	const parts = path.split(".");
	let current: unknown = obj;
	for (const part of parts) {
		if (
			current === null ||
			current === undefined ||
			typeof current !== "object"
		) {
			return undefined;
		}
		current = (current as Record<string, unknown>)[part];
	}
	return current;
}

/**
 * Creates a Payload afterChange hook that triggers translation via tools-api webhook.
 *
 * For versioned collections: triggers on first publish AND update-while-published.
 * For non-versioned collections: triggers on every save of English content.
 */
export function createTranslationHook(
	config: TranslationHookConfig,
): CollectionAfterChangeHook {
	const { collection, translatableFields, usesDrafts, statusField } = config;
	const resolvedStatusField =
		statusField ?? (usesDrafts ? "_status" : "status");

	return async ({ doc, previousDoc, req, context }) => {
		if (context?.skipHooks || context?.skipTranslation) {
			return doc;
		}

		const isEnglish = (req.locale ?? "en") === "en";
		if (!isEnglish) {
			return doc;
		}

		let shouldTrigger = false;

		if (usesDrafts) {
			const currentStatus = (doc as Record<string, unknown>)[
				resolvedStatusField
			];
			const previousStatus = (
				previousDoc as Record<string, unknown> | undefined
			)?.[resolvedStatusField];

			const wasPublished =
				previousStatus !== "published" && currentStatus === "published";
			const wasUpdatedWhilePublished =
				previousStatus === "published" && currentStatus === "published";

			shouldTrigger = wasPublished || wasUpdatedWhilePublished;
		} else {
			shouldTrigger = true;
		}

		if (!shouldTrigger) {
			return doc;
		}

		const webhookUrl =
			process.env.PLATFORM_WEBHOOK_URL ?? process.env.TOOLS_API_WEBHOOK_URL;
		const webhookSecret = process.env.TOOLS_API_WEBHOOK_SECRET;

		if (!(webhookUrl && webhookSecret)) {
			req.payload.logger.warn(
				`Translation webhook not configured for ${collection}: PLATFORM_WEBHOOK_URL or TOOLS_API_WEBHOOK_SECRET missing`,
			);
			return doc;
		}

		const entry: Record<string, unknown> = {
			id: doc.id,
			locale: "en",
		};

		const docRecord = doc as Record<string, unknown>;
		for (const field of translatableFields) {
			const value = getNestedField(docRecord, field);
			if (value !== undefined && value !== null) {
				entry[field] = value;
			}
		}

		try {
			const response = await fetch(
				`${webhookUrl}/api/webhooks/cms/content-updated`,
				{
					method: "POST",
					headers: {
						"Content-Type": "application/json",
						Authorization: `Bearer ${webhookSecret}`,
					},
					body: JSON.stringify({
						event: usesDrafts ? "entry.publish" : "entry.update",
						model: collection,
						entry,
						translatableFields,
					}),
				},
			);

			if (response.ok) {
				req.payload.logger.info(
					`Translation triggered for ${collection}/${doc.id}`,
				);
			} else {
				req.payload.logger.error(
					`Translation webhook failed for ${collection}/${doc.id}: ${response.status} ${response.statusText}`,
				);
			}
		} catch (error) {
			req.payload.logger.error(
				`Translation webhook error for ${collection}/${doc.id}: ${error instanceof Error ? error.message : "Unknown error"}`,
			);
		}

		return doc;
	};
}
