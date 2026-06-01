import type { Meta, StoryObj } from "@storybook/react-vite";
import {
	Select,
	SelectContent,
	SelectItem,
	SelectTrigger,
	SelectValue,
} from "@ui/components/ui/select";

const meta = {
	title: "Components/Forms/Select",
	component: Select,
	argTypes: {
		disabled: {
			control: "boolean",
			description: "Whether the select is disabled",
		},
	},
} satisfies Meta<typeof Select>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
	render: () => (
		<Select>
			<SelectTrigger className="w-48">
				<SelectValue placeholder="Select an option" />
			</SelectTrigger>
			<SelectContent>
				<SelectItem value="option-1">Option 1</SelectItem>
				<SelectItem value="option-2">Option 2</SelectItem>
				<SelectItem value="option-3">Option 3</SelectItem>
			</SelectContent>
		</Select>
	),
};

export const TriggerSizes: Story = {
	render: () => (
		<div className="flex flex-col gap-4">
			<Select>
				<SelectTrigger className="w-48">
					<SelectValue placeholder="Default size" />
				</SelectTrigger>
				<SelectContent>
					<SelectItem value="option-1">Option 1</SelectItem>
					<SelectItem value="option-2">Option 2</SelectItem>
				</SelectContent>
			</Select>
		</div>
	),
};

export const Disabled: Story = {
	render: () => (
		<Select disabled>
			<SelectTrigger className="w-48">
				<SelectValue placeholder="Disabled" />
			</SelectTrigger>
			<SelectContent>
				<SelectItem value="option-1">Option 1</SelectItem>
			</SelectContent>
		</Select>
	),
};
