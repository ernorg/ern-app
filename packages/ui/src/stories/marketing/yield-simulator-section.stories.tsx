import type { Meta, StoryObj } from "@storybook/react-vite";
import { YieldSimulatorSection } from "@ui/components/marketing/yield-simulator-section";

const meta = {
	title: "Marketing/Homepage/Yield Simulator",
	component: YieldSimulatorSection,
	parameters: {
		layout: "fullscreen",
	},
} satisfies Meta<typeof YieldSimulatorSection>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {};
