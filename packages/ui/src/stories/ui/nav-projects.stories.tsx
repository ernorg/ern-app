import { ChartLine, Folder, GridFour } from "@phosphor-icons/react";
import type { Meta, StoryObj } from "@storybook/react-vite";
import { type NavProject, NavProjects } from "@ui/components/ui/nav-projects";
import {
	Sidebar,
	SidebarContent,
	SidebarProvider,
} from "@ui/components/ui/sidebar";

const meta = {
	title: "Components/Navigation/Nav Projects",
	component: NavProjects,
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
} satisfies Meta<typeof NavProjects>;

export default meta;
type Story = StoryObj<typeof meta>;

const sampleProjects: NavProject[] = [
	{
		name: "Design System",
		url: "/projects/design-system",
		icon: GridFour,
	},
	{
		name: "Analytics Dashboard",
		url: "/projects/analytics",
		icon: ChartLine,
	},
	{
		name: "Documentation",
		url: "/projects/docs",
		icon: Folder,
	},
];

export const Default: Story = {
	args: {
		projects: sampleProjects,
		label: "Projects",
		onViewProject: (project) => console.log("View:", project.name),
		onShareProject: (project) => console.log("Share:", project.name),
		onDeleteProject: (project) => console.log("Delete:", project.name),
	},
};

export const WithoutActions: Story = {
	args: {
		projects: sampleProjects,
		label: "Projects",
	},
};

export const ViewOnly: Story = {
	args: {
		projects: sampleProjects,
		label: "Recent",
		onViewProject: (project) => console.log("View:", project.name),
	},
};
