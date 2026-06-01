import type { Block } from "payload";

export const Content: Block = {
	slug: "content",
	labels: {
		singular: "Content",
		plural: "Content Blocks",
	},
	fields: [
		{
			name: "content",
			type: "richText",
			required: true,
			localized: true,
		},
		{
			name: "width",
			type: "select",
			options: [
				{ label: "Narrow", value: "narrow" },
				{ label: "Medium", value: "medium" },
				{ label: "Wide", value: "wide" },
				{ label: "Full", value: "full" },
			],
			defaultValue: "medium",
		},
		{
			name: "alignment",
			type: "select",
			options: [
				{ label: "Left", value: "left" },
				{ label: "Center", value: "center" },
			],
			defaultValue: "left",
		},
	],
};
