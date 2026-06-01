import type { Access, CollectionConfig } from "payload";
import { createTranslationHook } from "../hooks/triggerTranslation";

const triggerTranslation = createTranslationHook({
	collection: "blog-posts",
	translatableFields: [
		"title",
		"excerpt",
		"content",
		"meta.title",
		"meta.description",
	],
	usesDrafts: true,
});

// Published posts are publicly readable
const readAccess: Access = ({ req: { user } }) => {
	if (user) {
		return true;
	}
	return { _status: { equals: "published" } };
};

// Only editors and admins can create/update/delete
const editorAccess: Access = ({ req: { user } }) => {
	if (!user) {
		return false;
	}
	return user.role === "admin" || user.role === "editor";
};

export const BlogPosts: CollectionConfig = {
	slug: "blog-posts",
	labels: {
		singular: "Post",
		plural: "Posts",
	},
	admin: {
		useAsTitle: "title",
		defaultColumns: ["title", "category", "author", "_status", "updatedAt"],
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
		{
			name: "excerpt",
			type: "textarea",
			localized: true,
			admin: {
				description: "Brief summary for cards and SEO",
			},
		},
		{
			name: "featuredImage",
			type: "upload",
			relationTo: "media",
		},
		{
			name: "category",
			type: "relationship",
			relationTo: "blog-categories",
			admin: {
				position: "sidebar",
			},
		},
		{
			name: "author",
			type: "relationship",
			relationTo: "users",
			admin: {
				position: "sidebar",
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
			name: "readingTime",
			type: "number",
			admin: {
				position: "sidebar",
				description: "Estimated reading time in minutes",
			},
		},
	],
};
