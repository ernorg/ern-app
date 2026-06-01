import type { Meta, StoryObj } from "@storybook/react-vite";
import { Footer } from "@ui/components/marketing/footer";
import { homepageFooterArgs } from "./homepage-content";

const meta = {
	title: "Marketing/Layout/Footer",
	component: Footer,
	parameters: {
		layout: "fullscreen",
	},
	decorators: [
		(Story) => (
			<div className="bg-background">
				<Story />
			</div>
		),
	],
	args: homepageFooterArgs,
} satisfies Meta<typeof Footer>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {};
