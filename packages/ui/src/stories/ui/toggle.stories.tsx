import {
	TextAlignCenter,
	TextAlignLeft,
	TextAlignRight,
} from "@phosphor-icons/react";
import type { Meta, StoryObj } from "@storybook/react-vite";
import { Toggle } from "@ui/components/ui/toggle";

const meta = {
	title: "Components/Actions/Toggle",
	component: Toggle,
	args: {
		variant: "default",
		size: "default",
		disabled: false,
	},
	argTypes: {
		variant: {
			control: "select",
			options: ["default", "outline"],
			description: "The visual style of the toggle",
		},
		size: {
			control: "select",
			options: ["default", "sm", "lg"],
			description: "The size of the toggle",
		},
		disabled: {
			control: "boolean",
			description: "Whether the toggle is disabled",
		},
	},
} satisfies Meta<typeof Toggle>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
	render: (args) => (
		<Toggle {...args} aria-label="Align left">
			<TextAlignLeft />
		</Toggle>
	),
};

export const Variants: Story = {
	render: () => (
		<div className="flex gap-2">
			<Toggle aria-label="Align left" variant="default">
				<TextAlignLeft />
			</Toggle>
			<Toggle aria-label="Align center" variant="outline">
				<TextAlignCenter />
			</Toggle>
		</div>
	),
};

export const Sizes: Story = {
	render: () => (
		<div className="flex items-center gap-2">
			<Toggle aria-label="Align left" size="sm">
				<TextAlignLeft />
			</Toggle>
			<Toggle aria-label="Align center" size="default">
				<TextAlignCenter />
			</Toggle>
			<Toggle aria-label="Align right" size="lg">
				<TextAlignRight />
			</Toggle>
		</div>
	),
};
