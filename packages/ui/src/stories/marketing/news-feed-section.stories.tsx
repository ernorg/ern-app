import type { Meta, StoryObj } from "@storybook/react-vite";
import { NewsFeedSection } from "@ui/components/marketing/news-feed-section";
import { homepageNewsFeedArgs } from "./homepage-content";

const meta = {
	title: "Marketing/Homepage/News Feed",
	component: NewsFeedSection,
	parameters: {
		layout: "fullscreen",
	},
	args: homepageNewsFeedArgs,
} satisfies Meta<typeof NewsFeedSection>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {};
