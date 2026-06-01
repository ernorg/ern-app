import type { Meta, StoryObj } from "@storybook/react-vite";
import { Label } from "@ui/components/ui/label";
import { Switch } from "@ui/components/ui/switch";

const meta = {
	title: "Components/Forms/Switch",
	component: Switch,
	args: {
		size: "default",
		disabled: false,
	},
	argTypes: {
		size: {
			control: "select",
			options: ["sm", "default", "lg"],
			description: "The size of the switch",
		},
		disabled: {
			control: "boolean",
			description: "Whether the switch is disabled",
		},
		checked: {
			control: "boolean",
			description: "Whether the switch is checked",
		},
	},
} satisfies Meta<typeof Switch>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
	render: (args) => (
		<div className="flex items-center gap-2">
			<Switch {...args} id="switch-default-notifications" />
			<Label htmlFor="switch-default-notifications">Enable notifications</Label>
		</div>
	),
};

export const Sizes: Story = {
	render: () => (
		<div className="flex flex-col gap-4">
			<div className="flex items-center gap-2">
				<Switch id="switch-sizes-small" size="sm" />
				<Label htmlFor="switch-sizes-small">Small switch</Label>
			</div>
			<div className="flex items-center gap-2">
				<Switch id="switch-sizes-default" size="default" />
				<Label htmlFor="switch-sizes-default">Default switch</Label>
			</div>
			<div className="flex items-center gap-2">
				<Switch id="switch-sizes-large" size="lg" />
				<Label htmlFor="switch-sizes-large">Large switch</Label>
			</div>
		</div>
	),
};
