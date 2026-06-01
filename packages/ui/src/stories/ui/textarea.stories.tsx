import type { Meta, StoryObj } from "@storybook/react-vite";
import { Textarea } from "@ui/components/ui/textarea";

const meta = {
	title: "Components/Forms/Textarea",
	component: Textarea,
	args: {
		placeholder: "Enter your message...",
		disabled: false,
	},
	argTypes: {
		placeholder: {
			control: "text",
			description: "Placeholder text",
		},
		disabled: {
			control: "boolean",
			description: "Whether the textarea is disabled",
		},
		rows: {
			control: "number",
			description: "Number of visible text lines",
		},
	},
} satisfies Meta<typeof Textarea>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {};

export const States: Story = {
	render: () => (
		<div className="flex w-80 flex-col gap-4">
			<Textarea placeholder="Default" />
			<Textarea disabled placeholder="Disabled" />
			<Textarea aria-invalid="true" placeholder="Invalid" />
		</div>
	),
};
