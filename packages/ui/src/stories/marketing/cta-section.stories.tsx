import type { Meta, StoryObj } from "@storybook/react-vite";
import { CtaSection } from "@ui/components/marketing/cta-section";
import { homepageCtaArgs } from "./homepage-content";

const meta = {
	title: "Marketing/Homepage/CTA",
	component: CtaSection,
	parameters: {
		layout: "fullscreen",
	},
	args: homepageCtaArgs,
} satisfies Meta<typeof CtaSection>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {};
