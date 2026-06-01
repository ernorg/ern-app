import type {
	Access,
	CollectionAfterChangeHook,
	CollectionConfig,
} from "payload";
import { createTranslationHook } from "../hooks/triggerTranslation";

interface LegalDocDoc {
	id: string | number;
	type: string;
	_status?: "draft" | "published";
}

const triggerTranslation = createTranslationHook({
	collection: "legal-docs",
	translatableFields: [
		"title",
		"summary",
		"content",
		"meta.title",
		"meta.description",
	],
	usesDrafts: true,
});

const revalidateMarketingSite: CollectionAfterChangeHook<LegalDocDoc> = async ({
	doc,
	previousDoc,
	req,
	context,
}) => {
	if (context?.skipHooks) {
		return doc;
	}

	const wasPublished =
		previousDoc?._status !== "published" && doc._status === "published";
	const wasUpdatedWhilePublished =
		previousDoc?._status === "published" && doc._status === "published";

	if (!(wasPublished || wasUpdatedWhilePublished)) {
		return doc;
	}

	const revalidationUrl = process.env.MARKETING_REVALIDATION_URL;
	const revalidationSecret = process.env.MARKETING_REVALIDATION_SECRET;

	if (!(revalidationUrl && revalidationSecret)) {
		req.payload.logger.warn(
			"Marketing revalidation not configured: MARKETING_REVALIDATION_URL or MARKETING_REVALIDATION_SECRET missing",
		);
		return doc;
	}

	const tags = ["legal-docs", `legal-doc-${doc.type}`];
	const params = new URLSearchParams();
	for (const tag of tags) {
		params.append("tag", tag);
	}

	try {
		const response = await fetch(
			`${revalidationUrl}/api/revalidate?${params.toString()}`,
			{
				method: "POST",
				headers: {
					"x-revalidation-secret": revalidationSecret,
				},
			},
		);

		if (response.ok) {
			req.payload.logger.info(
				`Marketing revalidation triggered for legal doc ${doc.id} (${doc.type})`,
			);
		} else {
			req.payload.logger.error(
				`Marketing revalidation failed: ${response.status} ${response.statusText}`,
			);
		}
	} catch (error) {
		req.payload.logger.error(
			`Marketing revalidation error: ${error instanceof Error ? error.message : "Unknown error"}`,
		);
	}

	return doc;
};

// Legal docs are publicly readable (needed for compliance)
const readAccess: Access = () => true;

// Editors and admins can manage legal documents
const editorAccess: Access = ({ req: { user } }) => {
	if (!user) {
		return false;
	}

	return user.role === "admin" || user.role === "editor";
};

export const LegalDocs: CollectionConfig = {
	slug: "legal-docs",
	labels: {
		singular: "Doc",
		plural: "Docs",
	},
	admin: {
		useAsTitle: "title",
		defaultColumns: ["title", "type", "version", "effectiveDate", "updatedAt"],
		group: "Legal",
	},
	access: {
		read: readAccess,
		create: editorAccess,
		update: editorAccess,
		delete: editorAccess,
	},
	hooks: {
		afterChange: [triggerTranslation, revalidateMarketingSite],
	},
	versions: {
		drafts: true,
		maxPerDoc: 50,
	},
	fields: [
		{
			name: "title",
			type: "text",
			required: true,
			localized: true,
		},
		{
			name: "slug",
			type: "text",
			required: true,
			unique: true,
			admin: {
				position: "sidebar",
			},
		},
		{
			name: "type",
			type: "select",
			required: true,
			options: [
				{ label: "Terms of Service", value: "terms" },
				{ label: "Privacy Policy", value: "privacy" },
				{ label: "Cookie Policy", value: "cookies" },
				{ label: "AML Policy", value: "aml" },
				{ label: "Risk Disclosure", value: "risk" },
				{ label: "Refund Policy", value: "refund" },
				{ label: "Other", value: "other" },
			],
			admin: {
				position: "sidebar",
			},
		},
		{
			name: "version",
			type: "text",
			required: true,
			admin: {
				position: "sidebar",
				description: "e.g., 1.0, 2.1",
			},
		},
		{
			name: "effectiveDate",
			type: "date",
			required: true,
			admin: {
				position: "sidebar",
			},
		},
		{
			name: "summary",
			type: "textarea",
			localized: true,
			admin: {
				description: "Brief summary of changes in this version",
			},
		},
		{
			name: "content",
			type: "richText",
			required: true,
			localized: true,
		},
		// SEO meta fields are now handled by @payloadcms/plugin-seo
		{
			name: "requiresAcceptance",
			type: "checkbox",
			defaultValue: false,
			admin: {
				position: "sidebar",
				description: "Users must accept this document",
			},
		},
	],
};
