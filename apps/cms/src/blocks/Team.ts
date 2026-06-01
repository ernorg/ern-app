import type { Block } from "payload";

export const Team: Block = {
	slug: "team",
	labels: {
		singular: "Team",
		plural: "Team Blocks",
	},
	fields: [
		{
			name: "members",
			type: "relationship",
			relationTo: "team-members",
			hasMany: true,
			required: true,
		},
	],
};
