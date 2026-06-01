import type { Meta, StoryObj } from "@storybook/react-vite";
import { Badge } from "@ui/components/ui/badge";

const meta = {
	title: "Components/Display/Badge",
	component: Badge,
	args: {
		children: "Badge",
		variant: "default",
	},
	argTypes: {
		variant: {
			control: "select",
			options: [
				"default",
				"secondary",
				"destructive",
				"outline",
				"error",
				"info",
				"success",
				"warning",
			],
			description: "The visual style of the badge",
		},
		children: {
			control: "text",
			description: "The badge content",
		},
	},
} satisfies Meta<typeof Badge>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {};

export const Variants: Story = {
	render: () => (
		<div className="flex flex-wrap gap-2">
			<Badge>Default</Badge>
			<Badge variant="secondary">Secondary</Badge>
			<Badge variant="outline">Outline</Badge>
			<Badge variant="destructive">Destructive</Badge>
			<Badge variant="info">Info</Badge>
			<Badge variant="success">Success</Badge>
			<Badge variant="warning">Warning</Badge>
			<Badge variant="error">Error</Badge>
		</div>
	),
};
