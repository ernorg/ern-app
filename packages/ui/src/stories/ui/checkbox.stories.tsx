import type { Meta, StoryObj } from "@storybook/react-vite";
import { Checkbox } from "@ui/components/ui/checkbox";
import { Label } from "@ui/components/ui/label";

const meta = {
	title: "Components/Forms/Checkbox",
	component: Checkbox,
	args: {
		disabled: false,
	},
	argTypes: {
		disabled: {
			control: "boolean",
			description: "Whether the checkbox is disabled",
		},
		checked: {
			control: "boolean",
			description: "Whether the checkbox is checked",
		},
	},
} satisfies Meta<typeof Checkbox>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
	render: (args) => (
		<div className="flex items-center gap-2">
			<Checkbox {...args} id="checkbox-default-terms" />
			<Label htmlFor="checkbox-default-terms">
				Accept terms and conditions
			</Label>
		</div>
	),
};

export const States: Story = {
	render: () => (
		<div className="flex flex-col gap-4">
			<div className="flex items-center gap-2">
				<Checkbox id="checkbox-states-unchecked" />
				<Label htmlFor="checkbox-states-unchecked">Unchecked</Label>
			</div>
			<div className="flex items-center gap-2">
				<Checkbox defaultChecked id="checkbox-states-checked" />
				<Label htmlFor="checkbox-states-checked">Checked</Label>
			</div>
			<div className="flex items-center gap-2">
				<Checkbox disabled id="checkbox-states-disabled" />
				<Label htmlFor="checkbox-states-disabled">Disabled</Label>
			</div>
			<div className="flex items-center gap-2">
				<Checkbox
					defaultChecked
					disabled
					id="checkbox-states-disabled-checked"
				/>
				<Label htmlFor="checkbox-states-disabled-checked">
					Disabled & Checked
				</Label>
			</div>
		</div>
	),
};
