import type { Access, CollectionConfig } from "payload";
import { createTranslationHook } from "../hooks/triggerTranslation";

// Only editors and admins can upload/manage media
const editorAccess: Access = ({ req: { user } }) => {
	if (!user) {
		return false;
	}
	return user.role === "admin" || user.role === "editor";
};

const triggerTranslation = createTranslationHook({
	collection: "media",
	translatableFields: ["alt"],
	usesDrafts: false,
});

export const Media: CollectionConfig = {
	slug: "media",
	access: {
		read: () => true,
		create: editorAccess,
		update: editorAccess,
		delete: editorAccess,
	},
	hooks: {
		afterChange: [triggerTranslation],
	},
	fields: [
		{
			name: "alt",
			type: "text",
			required: true,
			localized: true,
		},
	],
	upload: {
		mimeTypes: [
			"image/jpeg",
			"image/png",
			"image/gif",
			"image/webp",
			"image/svg+xml",
			"application/pdf",
		],
	},
};
