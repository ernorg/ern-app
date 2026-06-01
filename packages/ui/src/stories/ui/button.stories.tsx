import type { Meta, StoryObj } from "@storybook/react-vite";
import { Button } from "@ui/components/ui/button";

const meta = {
	title: "Components/Actions/Button",
	component: Button,
	args: {
		children: "Button",
		variant: "solid",
		colorScheme: "secondary",
		size: "default",
		disabled: false,
	},
	argTypes: {
		variant: {
			control: "select",
			options: ["solid", "soft", "ghost"],
			description: "The visual style of the button",
		},
		colorScheme: {
			control: "select",
			options: ["primary", "secondary", "destructive"],
			description: "The color scheme of the button",
		},
		size: {
			control: "select",
			options: [
				"sm",
				"default",
				"lg",
				"xl",
				"icon-sm",
				"icon",
				"icon-lg",
				"icon-xl",
			],
			description: "The size of the button",
		},
		disabled: {
			control: "boolean",
			description: "Whether the button is disabled",
		},
		children: {
			control: "text",
			description: "The button content",
		},
	},
} satisfies Meta<typeof Button>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {};

export const AllVariants: Story = {
	render: () => (
		<div className="space-y-6">
			<div className="space-y-2">
				<p className="font-mono text-muted-foreground text-xs uppercase tracking-wider">
					Primary
				</p>
				<div className="flex flex-wrap items-center gap-4">
					<Button colorScheme="primary" variant="solid">
						Solid
					</Button>
					<Button colorScheme="primary" variant="ghost">
						Ghost
					</Button>
				</div>
			</div>
			<div className="space-y-2">
				<p className="font-mono text-muted-foreground text-xs uppercase tracking-wider">
					Secondary
				</p>
				<div className="flex flex-wrap items-center gap-4">
					<Button colorScheme="secondary" variant="solid">
						Solid
					</Button>
					<Button colorScheme="secondary" variant="ghost">
						Ghost
					</Button>
				</div>
			</div>
			<div className="space-y-2">
				<p className="font-mono text-muted-foreground text-xs uppercase tracking-wider">
					Destructive
				</p>
				<div className="flex flex-wrap items-center gap-4">
					<Button colorScheme="destructive" variant="solid">
						Solid
					</Button>
					<Button colorScheme="destructive" variant="ghost">
						Ghost
					</Button>
				</div>
			</div>
		</div>
	),
};

export const Sizes: Story = {
	render: () => (
		<div className="flex flex-wrap items-center gap-4">
			<Button size="sm">Small</Button>
			<Button size="default">Default</Button>
			<Button size="lg">Large</Button>
			<Button size="xl">Extra Large</Button>
		</div>
	),
};
