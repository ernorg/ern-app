import type { Meta, StoryObj } from "@storybook/react-vite";
import { Input } from "@ui/components/ui/input";

const meta = {
	title: "Components/Forms/Input",
	component: Input,
	args: {
		placeholder: "Enter text...",
		disabled: false,
		type: "text",
	},
	argTypes: {
		placeholder: {
			control: "text",
			description: "Placeholder text",
		},
		disabled: {
			control: "boolean",
			description: "Whether the input is disabled",
		},
		type: {
			control: "select",
			options: ["text", "email", "password", "number", "tel", "url", "search"],
			description: "The input type",
		},
	},
} satisfies Meta<typeof Input>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {};

export const Types: Story = {
	render: () => (
		<div className="flex w-80 flex-col gap-4">
			<Input placeholder="Text input" type="text" />
			<Input placeholder="Email input" type="email" />
			<Input placeholder="Password input" type="password" />
			<Input placeholder="Number input" type="number" />
		</div>
	),
};

export const States: Story = {
	render: () => (
		<div className="flex w-80 flex-col gap-4">
			<Input placeholder="Default" />
			<Input disabled placeholder="Disabled" />
			<Input aria-invalid="true" placeholder="Invalid" />
		</div>
	),
};
