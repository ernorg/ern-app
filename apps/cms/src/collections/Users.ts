import type { Access, CollectionConfig } from "payload";

// Users can only read/update their own data
const isAdminOrSelf: Access = ({ req: { user } }) => {
	if (!user) {
		return false;
	}
	if (user.role === "admin") {
		return true;
	}
	return { id: { equals: user.id } };
};

// Only admins can create/delete users
const isAdmin: Access = ({ req: { user } }) => {
	return user?.role === "admin";
};

export const Users: CollectionConfig = {
	slug: "users",
	admin: {
		useAsTitle: "email",
	},
	auth: true,
	access: {
		read: isAdminOrSelf,
		create: isAdmin,
		update: isAdminOrSelf,
		delete: isAdmin,
	},
	fields: [
		{
			name: "role",
			type: "select",
			required: true,
			defaultValue: "editor",
			options: [
				{ label: "Admin", value: "admin" },
				{ label: "Editor", value: "editor" },
			],
			access: {
				// Only admins can change roles
				update: ({ req: { user } }) => user?.role === "admin",
			},
			admin: {
				position: "sidebar",
			},
		},
		{
			name: "name",
			type: "text",
		},
	],
};
