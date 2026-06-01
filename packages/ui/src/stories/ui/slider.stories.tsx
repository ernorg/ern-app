import type { Meta, StoryObj } from "@storybook/react-vite";
import { Slider } from "@ui/components/ui/slider";

const meta = {
	title: "Components/Forms/Slider",
	component: Slider,
	args: {
		min: 0,
		max: 100,
		step: 1,
		disabled: false,
	},
	argTypes: {
		min: {
			control: "number",
			description: "Minimum value",
		},
		max: {
			control: "number",
			description: "Maximum value",
		},
		step: {
			control: "number",
			description: "Step increment",
		},
		disabled: {
			control: "boolean",
			description: "Whether the slider is disabled",
		},
		orientation: {
			control: "select",
			options: ["horizontal", "vertical"],
			description: "The orientation of the slider",
		},
	},
} satisfies Meta<typeof Slider>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
	render: (args) => <Slider {...args} className="w-64" defaultValue={[50]} />,
};

export const Range: Story = {
	render: () => <Slider className="w-64" defaultValue={[25, 75]} max={100} />,
};

export const Disabled: Story = {
	render: () => (
		<Slider className="w-64" defaultValue={[50]} disabled max={100} />
	),
};
