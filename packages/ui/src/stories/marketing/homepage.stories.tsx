import type { Meta, StoryObj } from "@storybook/react-vite";
import { HomepageStoryPage } from "./homepage-content";

const meta = {
	title: "Marketing/Homepage/Page",
	component: HomepageStoryPage,
	parameters: {
		layout: "fullscreen",
	},
} satisfies Meta<typeof HomepageStoryPage>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {};
