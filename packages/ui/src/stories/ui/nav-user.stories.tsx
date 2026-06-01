import type { Meta, StoryObj } from "@storybook/react-vite";
import { NavUser, type NavUserData } from "@ui/components/ui/nav-user";
import {
	Sidebar,
	SidebarFooter,
	SidebarProvider,
} from "@ui/components/ui/sidebar";

const meta = {
	title: "Components/Navigation/Nav User",
	component: NavUser,
	decorators: [
		(Story) => (
			<SidebarProvider>
				<Sidebar>
					<SidebarFooter>
						<Story />
					</SidebarFooter>
				</Sidebar>
			</SidebarProvider>
		),
	],
} satisfies Meta<typeof NavUser>;

export default meta;
type Story = StoryObj<typeof meta>;

const sampleUser: NavUserData = {
	name: "John Doe",
	email: "john@example.com",
	avatar: "https://github.com/shadcn.png",
};

export const Default: Story = {
	args: {
		user: sampleUser,
		onUpgrade: () => console.log("Upgrade clicked"),
		onAccount: () => console.log("Account clicked"),
		onBilling: () => console.log("Billing clicked"),
		onNotifications: () => console.log("Notifications clicked"),
		onLogout: () => console.log("Logout clicked"),
	},
};

export const WithoutAvatar: Story = {
	args: {
		user: {
			name: "Jane Smith",
			email: "jane@example.com",
		},
		onAccount: () => console.log("Account clicked"),
		onLogout: () => console.log("Logout clicked"),
	},
};

export const MinimalMenu: Story = {
	args: {
		user: sampleUser,
		onLogout: () => console.log("Logout clicked"),
	},
};
