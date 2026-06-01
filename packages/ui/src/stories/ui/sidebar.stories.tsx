import {
	ChartLine,
	ChatCircleDots,
	Folder,
	Gear,
	GridFour,
	SquaresFour,
} from "@phosphor-icons/react";
import type { Meta, StoryObj } from "@storybook/react-vite";
import {
	Breadcrumb,
	BreadcrumbItem,
	BreadcrumbList,
	BreadcrumbPage,
} from "@ui/components/ui/breadcrumb";
import { Logo } from "@ui/components/ui/logo";
import { NavMain, type NavMainItem } from "@ui/components/ui/nav-main";
import { type NavProject, NavProjects } from "@ui/components/ui/nav-projects";
import { NavUser, type NavUserData } from "@ui/components/ui/nav-user";
import { Separator } from "@ui/components/ui/separator";
import {
	Sidebar,
	SidebarContent,
	SidebarFooter,
	SidebarHeader,
	SidebarInset,
	SidebarMenu,
	SidebarMenuButton,
	SidebarMenuItem,
	SidebarProvider,
	SidebarRail,
	SidebarTrigger,
} from "@ui/components/ui/sidebar";

const meta = {
	title: "Components/Layout/Sidebar",
	component: Sidebar,
	parameters: {
		layout: "fullscreen",
	},
} satisfies Meta<typeof Sidebar>;

export default meta;
type Story = StoryObj<typeof meta>;

const navMainItems: NavMainItem[] = [
	{
		title: "Dashboard",
		url: "#",
		icon: SquaresFour,
		isActive: true,
	},
	{
		title: "Chat",
		url: "#",
		icon: ChatCircleDots,
		items: [
			{ title: "All Chats", url: "#" },
			{ title: "New Chat", url: "#" },
			{ title: "Archive", url: "#" },
		],
	},
	{
		title: "Settings",
		url: "#",
		icon: Gear,
		items: [
			{ title: "General", url: "#" },
			{ title: "Profile", url: "#" },
			{ title: "Notifications", url: "#" },
		],
	},
];

const projects: NavProject[] = [
	{
		name: "Design System",
		url: "#",
		icon: GridFour,
	},
	{
		name: "Analytics Dashboard",
		url: "#",
		icon: ChartLine,
	},
	{
		name: "Documentation",
		url: "#",
		icon: Folder,
	},
];

const user: NavUserData = {
	name: "John Doe",
	email: "john@example.com",
	avatar: "https://github.com/shadcn.png",
};

function SidebarDemo() {
	return (
		<SidebarProvider>
			<Sidebar collapsible="icon">
				<SidebarHeader>
					<SidebarMenu>
						<SidebarMenuItem>
							<SidebarMenuButton
								className="data-open:bg-sidebar-accent data-open:text-sidebar-accent-foreground"
								size="lg"
							>
								<div className="flex aspect-square size-8 items-center justify-center rounded-lg bg-sidebar-primary text-sidebar-primary-foreground">
									<Logo size="xs" variant="icon" />
								</div>
								<div className="grid flex-1 text-left text-sm leading-tight">
									<span className="truncate font-semibold">Ern</span>

									<span className="truncate font-semibold">Ern</span>

									<span className="truncate text-xs">Internal Tools</span>
								</div>
							</SidebarMenuButton>
						</SidebarMenuItem>
					</SidebarMenu>
				</SidebarHeader>
				<SidebarContent>
					<NavMain items={navMainItems} label="Platform" />
					<NavProjects
						label="Projects"
						onDeleteProject={(p) => console.log("Delete:", p.name)}
						onShareProject={(p) => console.log("Share:", p.name)}
						onViewProject={(p) => console.log("View:", p.name)}
						projects={projects}
					/>
				</SidebarContent>
				<SidebarFooter>
					<NavUser
						onAccount={() => console.log("Account")}
						onBilling={() => console.log("Billing")}
						onLogout={() => console.log("Logout")}
						onNotifications={() => console.log("Notifications")}
						onUpgrade={() => console.log("Upgrade")}
						user={user}
					/>
				</SidebarFooter>
				<SidebarRail />
			</Sidebar>
			<SidebarInset>
				<header className="flex h-16 shrink-0 items-center gap-2 border-b px-4 transition-[width,height] ease-linear group-has-data-[collapsible=icon]/sidebar-wrapper:h-12">
					<SidebarTrigger className="-ml-1" />
					<Separator className="mr-2 h-4" orientation="vertical" />
					<Breadcrumb>
						<BreadcrumbList>
							<BreadcrumbItem className="hidden md:block">
								<BreadcrumbPage>Dashboard</BreadcrumbPage>
							</BreadcrumbItem>
						</BreadcrumbList>
					</Breadcrumb>
				</header>
				<main className="flex flex-1 flex-col gap-4 p-4">
					<div className="grid auto-rows-min gap-4 md:grid-cols-3">
						<div className="aspect-video rounded-xl bg-muted/50" />
						<div className="aspect-video rounded-xl bg-muted/50" />
						<div className="aspect-video rounded-xl bg-muted/50" />
					</div>
					<div className="min-h-[100vh] flex-1 rounded-xl bg-muted/50 md:min-h-min" />
				</main>
			</SidebarInset>
		</SidebarProvider>
	);
}

export const Default: Story = {
	render: () => <SidebarDemo />,
};

export const Collapsed: Story = {
	render: () => (
		<SidebarProvider defaultOpen={false}>
			<Sidebar collapsible="icon">
				<SidebarHeader>
					<SidebarMenu>
						<SidebarMenuItem>
							<SidebarMenuButton
								className="data-open:bg-sidebar-accent data-open:text-sidebar-accent-foreground"
								size="lg"
							>
								<div className="flex aspect-square size-8 items-center justify-center rounded-lg bg-sidebar-primary text-sidebar-primary-foreground">
									<Logo size="xs" variant="icon" />
								</div>
								<div className="grid flex-1 text-left text-sm leading-tight">
									<span className="truncate font-semibold">Ern</span>

									<span className="truncate font-semibold">Ern</span>

									<span className="truncate text-xs">Internal Tools</span>
								</div>
							</SidebarMenuButton>
						</SidebarMenuItem>
					</SidebarMenu>
				</SidebarHeader>
				<SidebarContent>
					<NavMain items={navMainItems} label="Platform" />
					<NavProjects
						label="Projects"
						onDeleteProject={(p) => console.log("Delete:", p.name)}
						onShareProject={(p) => console.log("Share:", p.name)}
						onViewProject={(p) => console.log("View:", p.name)}
						projects={projects}
					/>
				</SidebarContent>
				<SidebarFooter>
					<NavUser
						onAccount={() => console.log("Account")}
						onLogout={() => console.log("Logout")}
						user={user}
					/>
				</SidebarFooter>
				<SidebarRail />
			</Sidebar>
			<SidebarInset>
				<header className="flex h-16 shrink-0 items-center gap-2 border-b px-4 transition-[width,height] ease-linear group-has-data-[collapsible=icon]/sidebar-wrapper:h-12">
					<SidebarTrigger className="-ml-1" />
					<Separator className="mr-2 h-4" orientation="vertical" />
					<Breadcrumb>
						<BreadcrumbList>
							<BreadcrumbItem className="hidden md:block">
								<BreadcrumbPage>Dashboard</BreadcrumbPage>
							</BreadcrumbItem>
						</BreadcrumbList>
					</Breadcrumb>
				</header>
				<main className="flex flex-1 flex-col gap-4 p-4">
					<div className="grid auto-rows-min gap-4 md:grid-cols-3">
						<div className="aspect-video rounded-xl bg-muted/50" />
						<div className="aspect-video rounded-xl bg-muted/50" />
						<div className="aspect-video rounded-xl bg-muted/50" />
					</div>
					<div className="min-h-[100vh] flex-1 rounded-xl bg-muted/50 md:min-h-min" />
				</main>
			</SidebarInset>
		</SidebarProvider>
	),
};

export const Floating: Story = {
	render: () => (
		<SidebarProvider>
			<Sidebar collapsible="icon" variant="floating">
				<SidebarHeader>
					<SidebarMenu>
						<SidebarMenuItem>
							<SidebarMenuButton
								className="data-open:bg-sidebar-accent data-open:text-sidebar-accent-foreground"
								size="lg"
							>
								<div className="flex aspect-square size-8 items-center justify-center rounded-lg bg-sidebar-primary text-sidebar-primary-foreground">
									<Logo size="xs" variant="icon" />
								</div>
								<div className="grid flex-1 text-left text-sm leading-tight">
									<span className="truncate font-semibold">Ern</span>

									<span className="truncate font-semibold">Ern</span>

									<span className="truncate text-xs">Internal Tools</span>
								</div>
							</SidebarMenuButton>
						</SidebarMenuItem>
					</SidebarMenu>
				</SidebarHeader>
				<SidebarContent>
					<NavMain items={navMainItems} label="Platform" />
					<NavProjects
						label="Projects"
						onDeleteProject={(p) => console.log("Delete:", p.name)}
						onShareProject={(p) => console.log("Share:", p.name)}
						onViewProject={(p) => console.log("View:", p.name)}
						projects={projects}
					/>
				</SidebarContent>
				<SidebarFooter>
					<NavUser
						onAccount={() => console.log("Account")}
						onLogout={() => console.log("Logout")}
						user={user}
					/>
				</SidebarFooter>
				<SidebarRail />
			</Sidebar>
			<SidebarInset>
				<header className="flex h-16 shrink-0 items-center gap-2 border-b px-4 transition-[width,height] ease-linear group-has-data-[collapsible=icon]/sidebar-wrapper:h-12">
					<SidebarTrigger className="-ml-1" />
					<Separator className="mr-2 h-4" orientation="vertical" />
					<Breadcrumb>
						<BreadcrumbList>
							<BreadcrumbItem className="hidden md:block">
								<BreadcrumbPage>Dashboard</BreadcrumbPage>
							</BreadcrumbItem>
						</BreadcrumbList>
					</Breadcrumb>
				</header>
				<main className="flex flex-1 flex-col gap-4 p-4">
					<div className="grid auto-rows-min gap-4 md:grid-cols-3">
						<div className="aspect-video rounded-xl bg-muted/50" />
						<div className="aspect-video rounded-xl bg-muted/50" />
						<div className="aspect-video rounded-xl bg-muted/50" />
					</div>
					<div className="min-h-[100vh] flex-1 rounded-xl bg-muted/50 md:min-h-min" />
				</main>
			</SidebarInset>
		</SidebarProvider>
	),
};

export const Inset: Story = {
	render: () => (
		<SidebarProvider>
			<Sidebar collapsible="icon" variant="inset">
				<SidebarHeader>
					<SidebarMenu>
						<SidebarMenuItem>
							<SidebarMenuButton
								className="data-open:bg-sidebar-accent data-open:text-sidebar-accent-foreground"
								size="lg"
							>
								<div className="flex aspect-square size-8 items-center justify-center rounded-lg bg-sidebar-primary text-sidebar-primary-foreground">
									<Logo size="xs" variant="icon" />
								</div>
								<div className="grid flex-1 text-left text-sm leading-tight">
									<span className="truncate font-semibold">Ern</span>

									<span className="truncate font-semibold">Ern</span>

									<span className="truncate text-xs">Internal Tools</span>
								</div>
							</SidebarMenuButton>
						</SidebarMenuItem>
					</SidebarMenu>
				</SidebarHeader>
				<SidebarContent>
					<NavMain items={navMainItems} label="Platform" />
					<NavProjects
						label="Projects"
						onDeleteProject={(p) => console.log("Delete:", p.name)}
						onShareProject={(p) => console.log("Share:", p.name)}
						onViewProject={(p) => console.log("View:", p.name)}
						projects={projects}
					/>
				</SidebarContent>
				<SidebarFooter>
					<NavUser
						onAccount={() => console.log("Account")}
						onLogout={() => console.log("Logout")}
						user={user}
					/>
				</SidebarFooter>
				<SidebarRail />
			</Sidebar>
			<SidebarInset>
				<header className="flex h-16 shrink-0 items-center gap-2 border-b px-4 transition-[width,height] ease-linear group-has-data-[collapsible=icon]/sidebar-wrapper:h-12">
					<SidebarTrigger className="-ml-1" />
					<Separator className="mr-2 h-4" orientation="vertical" />
					<Breadcrumb>
						<BreadcrumbList>
							<BreadcrumbItem className="hidden md:block">
								<BreadcrumbPage>Dashboard</BreadcrumbPage>
							</BreadcrumbItem>
						</BreadcrumbList>
					</Breadcrumb>
				</header>
				<main className="flex flex-1 flex-col gap-4 p-4">
					<div className="grid auto-rows-min gap-4 md:grid-cols-3">
						<div className="aspect-video rounded-xl bg-muted/50" />
						<div className="aspect-video rounded-xl bg-muted/50" />
						<div className="aspect-video rounded-xl bg-muted/50" />
					</div>
					<div className="min-h-[100vh] flex-1 rounded-xl bg-muted/50 md:min-h-min" />
				</main>
			</SidebarInset>
		</SidebarProvider>
	),
};
