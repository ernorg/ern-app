import type { Meta, StoryObj } from "@storybook/react-vite";
import { ReferralSimulatorFocusSection } from "@ui/components/marketing/referral-simulator-focus-section";

const meta = {
	title: "Marketing/Share & Earn/Referral Simulator Focus",
	component: ReferralSimulatorFocusSection,
	parameters: {
		layout: "fullscreen",
	},
} satisfies Meta<typeof ReferralSimulatorFocusSection>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {};

export const CustomRate: Story = {
	args: {
		referralRate: 0.15,
		avgApy: 0.08,
	},
};
