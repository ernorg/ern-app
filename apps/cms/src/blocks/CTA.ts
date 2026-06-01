import type { Block } from "payload";

export const CTA: Block = {
	slug: "cta",
	labels: {
		singular: "Call to Action",
		plural: "Call to Actions",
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
			name: "primaryButton",
			type: "group",
			fields: [
				{
					name: "label",
					type: "text",
					required: true,
					localized: true,
				},
				{
					name: "url",
					type: "text",
					required: true,
				},
				{
					name: "variant",
					type: "select",
					options: [
						{ label: "Primary", value: "primary" },
						{ label: "Secondary", value: "secondary" },
					],
					defaultValue: "primary",
				},
			],
		},
		{
			name: "secondaryButton",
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
			name: "background",
			type: "select",
			options: [
				{ label: "Default", value: "default" },
				{ label: "Muted", value: "muted" },
				{ label: "Primary", value: "primary" },
				{ label: "Dark", value: "dark" },
			],
			defaultValue: "default",
		},
	],
};
