"use client";

import type { Icon } from "@phosphor-icons/react";
import { CaretRight } from "@phosphor-icons/react";
import {
	Collapsible,
	CollapsibleContent,
	CollapsibleTrigger,
} from "./collapsible";
import {
	SidebarGroup,
	SidebarGroupLabel,
	SidebarMenu,
	SidebarMenuButton,
	SidebarMenuItem,
	SidebarMenuSub,
	SidebarMenuSubButton,
	SidebarMenuSubItem,
} from "./sidebar";

export interface NavMainItem {
	title: string;
	url: string;
	icon?: Icon;
	isActive?: boolean;
	items?: {
		title: string;
		url: string;
	}[];
}

interface NavMainProps {
	items: NavMainItem[];
	label?: string;
	renderLink?: (props: {
		href: string;
		children: React.ReactNode;
		className?: string;
	}) => React.ReactNode;
}

function NavIcon({ icon: IconComponent }: { icon: Icon }) {
	return <IconComponent />;
}

export function NavMain({ items, label, renderLink }: NavMainProps) {
	const LinkWrapper = renderLink
		? ({ href, children }: { href: string; children: React.ReactNode }) =>
				renderLink({ href, children })
		: ({ href, children }: { href: string; children: React.ReactNode }) => (
				<a href={href}>{children}</a>
			);

	return (
		<SidebarGroup>
			{label && <SidebarGroupLabel>{label}</SidebarGroupLabel>}
			<SidebarMenu>
				{items.map((item) =>
					item.items?.length ? (
						<Collapsible
							className="group/collapsible"
							defaultOpen={item.isActive}
							key={item.title}
						>
							<SidebarMenuItem>
								<CollapsibleTrigger
									render={
										<SidebarMenuButton tooltip={item.title}>
											{item.icon && <NavIcon icon={item.icon} />}
											<span>{item.title}</span>
											<CaretRight className="ml-auto transition-transform duration-200 group-data-[state=open]/collapsible:rotate-90" />
										</SidebarMenuButton>
									}
								/>
								<CollapsibleContent>
									<SidebarMenuSub>
										{item.items.map((subItem) => (
											<SidebarMenuSubItem key={subItem.title}>
												<LinkWrapper href={subItem.url}>
													<SidebarMenuSubButton>
														<span>{subItem.title}</span>
													</SidebarMenuSubButton>
												</LinkWrapper>
											</SidebarMenuSubItem>
										))}
									</SidebarMenuSub>
								</CollapsibleContent>
							</SidebarMenuItem>
						</Collapsible>
					) : (
						<SidebarMenuItem key={item.title}>
							<LinkWrapper href={item.url}>
								<SidebarMenuButton
									isActive={item.isActive}
									tooltip={item.title}
								>
									{item.icon && <NavIcon icon={item.icon} />}
									<span>{item.title}</span>
								</SidebarMenuButton>
							</LinkWrapper>
						</SidebarMenuItem>
					),
				)}
			</SidebarMenu>
		</SidebarGroup>
	);
}
