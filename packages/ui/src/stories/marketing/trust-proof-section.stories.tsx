import type { Meta, StoryObj } from "@storybook/react-vite";
import { TrustProofSection } from "@ui/components/marketing/trust-proof-section";
import { homepageTrustProofArgs } from "./homepage-content";

const meta = {
	title: "Marketing/Homepage/Trust Proof",
	component: TrustProofSection,
	parameters: {
		layout: "fullscreen",
	},
	args: homepageTrustProofArgs,
} satisfies Meta<typeof TrustProofSection>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {};
