import {
	TextAlignCenter,
	TextAlignLeft,
	TextAlignRight,
} from "@phosphor-icons/react";
import type { Meta, StoryObj } from "@storybook/react-vite";
import { ToggleGroup, ToggleGroupItem } from "@ui/components/ui/toggle-group";

const meta = {
	title: "Components/Actions/Toggle Group",
	component: ToggleGroup,
	args: {
		variant: "default",
		size: "default",
		orientation: "horizontal",
	},
	argTypes: {
		variant: {
			control: "select",
			options: ["default", "outline"],
			description: "The visual style of the toggle group",
		},
		size: {
			control: "select",
			options: ["default", "sm", "lg"],
			description: "The size of the toggle items",
		},
		orientation: {
			control: "select",
			options: ["horizontal", "vertical"],
			description: "The orientation of the toggle group",
		},
	},
} satisfies Meta<typeof ToggleGroup>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
	render: (args) => (
		<ToggleGroup {...args} defaultValue={["left"]}>
			<ToggleGroupItem aria-label="Align left" value="left">
				<TextAlignLeft />
			</ToggleGroupItem>
			<ToggleGroupItem aria-label="Align center" value="center">
				<TextAlignCenter />
			</ToggleGroupItem>
			<ToggleGroupItem aria-label="Align right" value="right">
				<TextAlignRight />
			</ToggleGroupItem>
		</ToggleGroup>
	),
};

export const OutlineVariant: Story = {
	render: () => (
		<ToggleGroup defaultValue={["left"]} variant="outline">
			<ToggleGroupItem aria-label="Align left" value="left">
				<TextAlignLeft />
			</ToggleGroupItem>
			<ToggleGroupItem aria-label="Align center" value="center">
				<TextAlignCenter />
			</ToggleGroupItem>
			<ToggleGroupItem aria-label="Align right" value="right">
				<TextAlignRight />
			</ToggleGroupItem>
		</ToggleGroup>
	),
};

export const Vertical: Story = {
	render: () => (
		<ToggleGroup defaultValue={["left"]} orientation="vertical">
			<ToggleGroupItem aria-label="Align left" value="left">
				<TextAlignLeft />
			</ToggleGroupItem>
			<ToggleGroupItem aria-label="Align center" value="center">
				<TextAlignCenter />
			</ToggleGroupItem>
			<ToggleGroupItem aria-label="Align right" value="right">
				<TextAlignRight />
			</ToggleGroupItem>
		</ToggleGroup>
	),
};
