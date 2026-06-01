"use client";

import type { Icon } from "@phosphor-icons/react";
import { DotsThree, Folder, ShareNetwork, Trash } from "@phosphor-icons/react";
import {
	DropdownMenu,
	DropdownMenuContent,
	DropdownMenuItem,
	DropdownMenuSeparator,
	DropdownMenuTrigger,
} from "./dropdown-menu";
import {
	SidebarGroup,
	SidebarGroupLabel,
	SidebarMenu,
	SidebarMenuAction,
	SidebarMenuButton,
	SidebarMenuItem,
	useSidebar,
} from "./sidebar";

export interface NavProject {
	name: string;
	url: string;
	icon?: Icon;
}

interface NavProjectsProps {
	projects: NavProject[];
	label?: string;
	onViewProject?: (project: NavProject) => void;
	onShareProject?: (project: NavProject) => void;
	onDeleteProject?: (project: NavProject) => void;
	renderLink?: (props: {
		href: string;
		children: React.ReactNode;
	}) => React.ReactNode;
}

function NavProjectIcon({ icon: IconComponent }: { icon?: Icon }) {
	const Comp = IconComponent ?? Folder;
	return <Comp />;
}

export function NavProjects({
	projects,
	label = "Projects",
	onViewProject,
	onShareProject,
	onDeleteProject,
	renderLink,
}: NavProjectsProps) {
	const { isMobile } = useSidebar();

	const LinkWrapper = renderLink
		? ({ href, children }: { href: string; children: React.ReactNode }) =>
				renderLink({ href, children })
		: ({ href, children }: { href: string; children: React.ReactNode }) => (
				<a href={href}>{children}</a>
			);

	return (
		<SidebarGroup className="group-data-[collapsible=icon]:hidden">
			<SidebarGroupLabel>{label}</SidebarGroupLabel>
			<SidebarMenu>
				{projects.map((project) => (
					<SidebarMenuItem key={project.name}>
						<LinkWrapper href={project.url}>
							<SidebarMenuButton>
								<NavProjectIcon icon={project.icon} />
								<span>{project.name}</span>
							</SidebarMenuButton>
						</LinkWrapper>
						<DropdownMenu>
							<DropdownMenuTrigger render={<SidebarMenuAction showOnHover />}>
								<DotsThree />
								<span className="sr-only">More</span>
							</DropdownMenuTrigger>
							<DropdownMenuContent
								align={isMobile ? "end" : "start"}
								side={isMobile ? "bottom" : "right"}
							>
								{onViewProject && (
									<DropdownMenuItem onClick={() => onViewProject(project)}>
										<Folder />
										<span>View Project</span>
									</DropdownMenuItem>
								)}
								{onShareProject && (
									<DropdownMenuItem onClick={() => onShareProject(project)}>
										<ShareNetwork />
										<span>Share Project</span>
									</DropdownMenuItem>
								)}
								{(onViewProject || onShareProject) && onDeleteProject && (
									<DropdownMenuSeparator />
								)}
								{onDeleteProject && (
									<DropdownMenuItem
										onClick={() => onDeleteProject(project)}
										variant="destructive"
									>
										<Trash />
										<span>Delete Project</span>
									</DropdownMenuItem>
								)}
							</DropdownMenuContent>
						</DropdownMenu>
					</SidebarMenuItem>
				))}
			</SidebarMenu>
		</SidebarGroup>
	);
}
