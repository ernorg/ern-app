import type { Block } from "payload";

export const Hero: Block = {
	slug: "hero",
	labels: {
		singular: "Hero",
		plural: "Heroes",
	},
	fields: [
		{
			name: "headline",
			type: "text",
			required: true,
			localized: true,
		},
		{
			name: "subheadline",
			type: "textarea",
			localized: true,
		},
		{
			name: "image",
			type: "upload",
			relationTo: "media",
		},
		{
			name: "cta",
			type: "group",
			fields: [
				{
					name: "label",
					type: "text",
					localized: true,
				},
				{
					name: "url",
					type: "text",
				},
				{
					name: "variant",
					type: "select",
					options: [
						{ label: "Primary", value: "primary" },
						{ label: "Secondary", value: "secondary" },
						{ label: "Outline", value: "outline" },
					],
					defaultValue: "primary",
				},
			],
		},
		{
			name: "secondaryCta",
			type: "group",
			fields: [
				{
					name: "label",
					type: "text",
					localized: true,
				},
				{
					name: "url",
					type: "text",
				},
			],
		},
		{
			name: "alignment",
			type: "select",
			options: [
				{ label: "Left", value: "left" },
				{ label: "Center", value: "center" },
				{ label: "Right", value: "right" },
			],
			defaultValue: "center",
		},
	],
};
