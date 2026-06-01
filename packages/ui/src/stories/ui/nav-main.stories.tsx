import { ChatCircleDots, Gear, SquaresFour } from "@phosphor-icons/react";
import type { Meta, StoryObj } from "@storybook/react-vite";
import { NavMain, type NavMainItem } from "@ui/components/ui/nav-main";
import {
	Sidebar,
	SidebarContent,
	SidebarProvider,
} from "@ui/components/ui/sidebar";

const meta = {
	title: "Components/Navigation/Nav Main",
	component: NavMain,
	decorators: [
		(Story) => (
			<SidebarProvider>
				<Sidebar>
					<SidebarContent>
						<Story />
					</SidebarContent>
				</Sidebar>
			</SidebarProvider>
		),
	],
} satisfies Meta<typeof NavMain>;

export default meta;
type Story = StoryObj<typeof meta>;

const sampleItems: NavMainItem[] = [
	{
		title: "Dashboard",
		url: "/",
		icon: SquaresFour,
		isActive: true,
	},
	{
		title: "Chat",
		url: "/chat",
		icon: ChatCircleDots,
		items: [
			{ title: "All Chats", url: "/chat" },
			{ title: "New Chat", url: "/chat/new" },
			{ title: "Archive", url: "/chat/archive" },
		],
	},
	{
		title: "Settings",
		url: "/settings",
		icon: Gear,
		items: [
			{ title: "General", url: "/settings/general" },
			{ title: "Profile", url: "/settings/profile" },
			{ title: "Notifications", url: "/settings/notifications" },
		],
	},
];

export const Default: Story = {
	args: {
		items: sampleItems,
		label: "Platform",
	},
};

export const WithoutLabel: Story = {
	args: {
		items: sampleItems,
	},
};

export const SimpleItems: Story = {
	args: {
		items: [
			{
				title: "Dashboard",
				url: "/",
				icon: SquaresFour,
				isActive: true,
			},
			{
				title: "Messages",
				url: "/messages",
				icon: ChatCircleDots,
			},
			{
				title: "Settings",
				url: "/settings",
				icon: Gear,
			},
		],
		label: "Navigation",
	},
};
