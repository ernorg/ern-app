import type { Meta, StoryObj } from "@storybook/react-vite";
import { AppShowcaseSection } from "@ui/components/marketing/app-showcase-section";
import { homepageAppShowcaseArgs } from "./homepage-content";

const meta = {
	title: "Marketing/Homepage/App Showcase",
	component: AppShowcaseSection,
	parameters: {
		layout: "fullscreen",
	},
	args: homepageAppShowcaseArgs,
} satisfies Meta<typeof AppShowcaseSection>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {};
