import type { Access, CollectionConfig } from "payload";
import { createTranslationHook } from "../hooks/triggerTranslation";

const triggerTranslation = createTranslationHook({
	collection: "team-members",
	translatableFields: ["role"],
	usesDrafts: false,
});

const readAccess: Access = () => true;

const editorAccess: Access = ({ req: { user } }) => {
	if (!user) {
		return false;
	}
	return user.role === "admin" || user.role === "editor";
};

export const TeamMembers: CollectionConfig = {
	slug: "team-members",
	labels: {
		singular: "Team Member",
		plural: "Team Members",
	},
	admin: {
		useAsTitle: "name",
		defaultColumns: ["name", "role", "photo", "updatedAt"],
		group: "Content",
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
			// Not localized — proper names are locale-invariant
			name: "name",
			type: "text",
			required: true,
		},
		{
			name: "role",
			type: "text",
			required: true,
			localized: true,
		},
		{
			name: "photo",
			type: "upload",
			relationTo: "media",
			required: true,
		},
	],
};
