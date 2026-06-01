import type { Access, CollectionConfig } from "payload";
import { pageBlocks } from "../blocks";
import { createTranslationHook } from "../hooks/triggerTranslation";

// Published pages are publicly readable
const readAccess: Access = ({ req: { user } }) => {
	// Authenticated users can read all pages
	if (user) {
		return true;
	}
	// Public can only read published pages
	return { _status: { equals: "published" } };
};

// Only editors and admins can create/update/delete
const editorAccess: Access = ({ req: { user } }) => {
	if (!user) {
		return false;
	}
	return user.role === "admin" || user.role === "editor";
};

const triggerTranslation = createTranslationHook({
	collection: "pages",
	translatableFields: ["title", "meta.title", "meta.description"],
	usesDrafts: true,
});

export const Pages: CollectionConfig = {
	slug: "pages",
	admin: {
		useAsTitle: "title",
		defaultColumns: ["title", "slug", "_status", "updatedAt"],
	},
	access: {
		read: readAccess,
		create: editorAccess,
		update: editorAccess,
		delete: editorAccess,
	},
	hooks: {
		afterChange: [triggerTranslation],
	},
	versions: {
		drafts: true,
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
		// SEO meta fields are now handled by @payloadcms/plugin-seo
		{
			name: "layout",
			type: "blocks",
			blocks: pageBlocks,
			required: true,
		},
	],
};
