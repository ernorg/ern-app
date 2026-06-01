import type { Meta, StoryObj } from "@storybook/react-vite";
import {
	Tabs,
	TabsContent,
	TabsList,
	TabsTrigger,
} from "@ui/components/ui/tabs";

const meta = {
	title: "Components/Navigation/Tabs",
	component: Tabs,
	args: {
		orientation: "horizontal",
	},
	argTypes: {
		orientation: {
			control: "select",
			options: ["horizontal", "vertical"],
			description: "The orientation of the tabs",
		},
	},
} satisfies Meta<typeof Tabs>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {
	render: (args) => (
		<Tabs {...args} className="w-96" defaultValue="account">
			<TabsList>
				<TabsTrigger value="account">Account</TabsTrigger>
				<TabsTrigger value="password">Password</TabsTrigger>
				<TabsTrigger value="settings">Settings</TabsTrigger>
			</TabsList>
			<TabsContent className="p-4" value="account">
				Manage your account settings and preferences.
			</TabsContent>
			<TabsContent className="p-4" value="password">
				Change your password here.
			</TabsContent>
			<TabsContent className="p-4" value="settings">
				Configure additional settings.
			</TabsContent>
		</Tabs>
	),
};

export const UnderlineVariant: Story = {
	render: () => (
		<Tabs className="w-96" defaultValue="account">
			<TabsList variant="underline">
				<TabsTrigger value="account">Account</TabsTrigger>
				<TabsTrigger value="password">Password</TabsTrigger>
				<TabsTrigger value="settings">Settings</TabsTrigger>
			</TabsList>
			<TabsContent className="p-4" value="account">
				Manage your account settings and preferences.
			</TabsContent>
			<TabsContent className="p-4" value="password">
				Change your password here.
			</TabsContent>
			<TabsContent className="p-4" value="settings">
				Configure additional settings.
			</TabsContent>
		</Tabs>
	),
};

export const Vertical: Story = {
	render: () => (
		<Tabs className="w-96" defaultValue="account" orientation="vertical">
			<TabsList>
				<TabsTrigger value="account">Account</TabsTrigger>
				<TabsTrigger value="password">Password</TabsTrigger>
				<TabsTrigger value="settings">Settings</TabsTrigger>
			</TabsList>
			<TabsContent className="p-4" value="account">
				Manage your account settings and preferences.
			</TabsContent>
			<TabsContent className="p-4" value="password">
				Change your password here.
			</TabsContent>
			<TabsContent className="p-4" value="settings">
				Configure additional settings.
			</TabsContent>
		</Tabs>
	),
};
