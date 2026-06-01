import type { Meta, StoryObj } from "@storybook/react-vite";
import {
	Progress,
	ProgressLabel,
	ProgressValue,
} from "@ui/components/ui/progress";

const meta = {
	title: "Components/Display/Progress",
	component: Progress,
	args: {
		value: 60,
	},
	argTypes: {
		value: {
			control: { type: "range", min: 0, max: 100 },
			description: "The current progress value (0-100)",
		},
	},
} satisfies Meta<typeof Progress>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
	render: (args) => (
		<Progress {...args} className="w-64">
			<ProgressLabel>Uploading...</ProgressLabel>
			<ProgressValue />
		</Progress>
	),
};

export const WithoutLabel: Story = {
	args: {
		value: 40,
	},
	render: (args) => <Progress {...args} className="w-64" />,
};
