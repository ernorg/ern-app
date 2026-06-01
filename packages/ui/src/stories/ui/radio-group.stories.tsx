import type { Meta, StoryObj } from "@storybook/react-vite";
import { Label } from "@ui/components/ui/label";
import { RadioGroup, RadioGroupItem } from "@ui/components/ui/radio-group";

const meta = {
	title: "Components/Forms/Radio Group",
	component: RadioGroup,
	args: {
		disabled: false,
	},
	argTypes: {
		disabled: {
			control: "boolean",
			description: "Whether the radio group is disabled",
		},
		orientation: {
			control: "select",
			options: ["horizontal", "vertical"],
			description: "The orientation of the radio group",
		},
	},
} satisfies Meta<typeof RadioGroup>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
	render: (args) => (
		<RadioGroup {...args} className="w-48" defaultValue="option-1">
			<div className="flex items-center gap-2">
				<RadioGroupItem id="radio-default-1" value="option-1" />
				<Label htmlFor="radio-default-1">Option 1</Label>
			</div>
			<div className="flex items-center gap-2">
				<RadioGroupItem id="radio-default-2" value="option-2" />
				<Label htmlFor="radio-default-2">Option 2</Label>
			</div>
			<div className="flex items-center gap-2">
				<RadioGroupItem id="radio-default-3" value="option-3" />
				<Label htmlFor="radio-default-3">Option 3</Label>
			</div>
		</RadioGroup>
	),
};

export const Disabled: Story = {
	render: () => (
		<RadioGroup className="w-48" defaultValue="option-1" disabled>
			<div className="flex items-center gap-2">
				<RadioGroupItem id="radio-disabled-1" value="option-1" />
				<Label htmlFor="radio-disabled-1">Option 1</Label>
			</div>
			<div className="flex items-center gap-2">
				<RadioGroupItem id="radio-disabled-2" value="option-2" />
				<Label htmlFor="radio-disabled-2">Option 2</Label>
			</div>
		</RadioGroup>
	),
};
