import type { Access, CollectionConfig } from "payload";
import { createTranslationHook } from "../hooks/triggerTranslation";

// Categories are publicly readable
const readAccess: Access = () => true;

// Only editors and admins can manage categories
const editorAccess: Access = ({ req: { user } }) => {
	if (!user) {
		return false;
	}
	return user.role === "admin" || user.role === "editor";
};

const triggerTranslation = createTranslationHook({
	collection: "blog-categories",
	translatableFields: ["name", "description"],
	usesDrafts: false,
});

export const BlogCategories: CollectionConfig = {
	slug: "blog-categories",
	labels: {
		singular: "Category",
		plural: "Categories",
	},
	admin: {
		useAsTitle: "name",
		group: "Blog",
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
	fields: [
		{
			name: "name",
			type: "text",
			required: true,
			localized: true,
		},
		{
			name: "slug",
			type: "text",
			required: true,
			unique: true,
		},
		{
			name: "description",
			type: "textarea",
			localized: true,
		},
		{
			name: "tone",
			type: "select",
			options: [
				{ label: "Primary (orange)", value: "primary" },
				{ label: "Emerald (green)", value: "emerald" },
				{ label: "Blue", value: "blue" },
				{ label: "Graphite (neutral)", value: "graphite" },
				{ label: "Violet (purple)", value: "violet" },
				{ label: "Amber (gold)", value: "amber" },
				{ label: "Rose (pink)", value: "rose" },
			],
			defaultValue: "primary",
			admin: {
				description: "Accent colour used on the marketing site",
			},
		},
	],
};
