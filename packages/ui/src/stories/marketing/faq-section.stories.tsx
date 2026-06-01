import type { Meta, StoryObj } from "@storybook/react-vite";
import { FaqSection } from "@ui/components/marketing/faq-section";
import { homepageFaqArgs } from "./homepage-content";

const meta = {
	title: "Marketing/Homepage/FAQ",
	component: FaqSection,
	parameters: {
		layout: "fullscreen",
	},
	args: homepageFaqArgs,
} satisfies Meta<typeof FaqSection>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {};
