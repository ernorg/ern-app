import type { Meta, StoryObj } from "@storybook/react-vite";
import { Navbar } from "@ui/components/marketing/navbar";
import { homepageNavbarArgs } from "./homepage-content";

const meta = {
	title: "Marketing/Homepage/Navbar",
	component: Navbar,
	parameters: {
		layout: "fullscreen",
	},
	args: homepageNavbarArgs,
	decorators: [
		(Story) => (
			<div className="min-h-[400px] bg-gray-50">
				<Story />
				<div className="px-8 pt-20">
					<p className="text-muted-foreground">
						Scroll down to see the navbar background change
					</p>
					<div className="h-[800px]" />
				</div>
			</div>
		),
	],
} satisfies Meta<typeof Navbar>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {};
