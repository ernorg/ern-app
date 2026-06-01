import type { Meta, StoryObj } from "@storybook/react-vite";
import { HeroSection } from "@ui/components/marketing/hero-section";
import { homepageHeroArgs } from "./homepage-content";

const meta = {
	title: "Marketing/Homepage/Hero",
	component: HeroSection,
	parameters: {
		layout: "fullscreen",
	},
	args: homepageHeroArgs,
} satisfies Meta<typeof HeroSection>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {};
