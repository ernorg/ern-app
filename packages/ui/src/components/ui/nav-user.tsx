"use client";

import {
	Bell,
	CaretUp,
	CreditCard,
	Crown,
	SealCheck,
	SignOut,
} from "@phosphor-icons/react";
import { Avatar, AvatarFallback, AvatarImage } from "./avatar";
import {
	DropdownMenu,
	DropdownMenuContent,
	DropdownMenuGroup,
	DropdownMenuItem,
	DropdownMenuLabel,
	DropdownMenuSeparator,
	DropdownMenuTrigger,
} from "./dropdown-menu";
import {
	SidebarMenu,
	SidebarMenuButton,
	SidebarMenuItem,
	useSidebar,
} from "./sidebar";

export interface NavUserData {
	name: string;
	email: string;
	avatar?: string;
}

interface NavUserMenuItem {
	label: string;
	icon?: React.ReactNode;
	onClick?: () => void;
}

interface NavUserMenuGroup {
	items: NavUserMenuItem[];
}

interface NavUserProps {
	user: NavUserData;
	menuGroups?: NavUserMenuGroup[];
	onUpgrade?: () => void;
	onAccount?: () => void;
	onBilling?: () => void;
	onNotifications?: () => void;
	onLogout?: () => void;
}

function getInitials(name: string): string {
	return name
		.split(" ")
		.map((n) => n[0])
		.join("")
		.toUpperCase()
		.slice(0, 2);
}

export function NavUser({
	user,
	menuGroups,
	onUpgrade,
	onAccount,
	onBilling,
	onNotifications,
	onLogout,
}: NavUserProps) {
	const { isMobile } = useSidebar();

	const handleMenuAction = async (
		action: (() => void | Promise<void>) | undefined,
	) => {
		if (!action) {
			return;
		}

		try {
			await action();
		} catch (error) {
			console.error("Nav user action failed", error);
		}
	};

	const defaultMenuGroups: NavUserMenuGroup[] = [
		{
			items: [
				...(onUpgrade
					? [
							{
								label: "Upgrade to Pro",
								icon: <Crown />,
								onClick: onUpgrade,
							},
						]
					: []),
			],
		},
		{
			items: [
				...(onAccount
					? [
							{
								label: "Account",
								icon: <SealCheck />,
								onClick: onAccount,
							},
						]
					: []),
				...(onBilling
					? [
							{
								label: "Billing",
								icon: <CreditCard />,
								onClick: onBilling,
							},
						]
					: []),
				...(onNotifications
					? [
							{
								label: "Notifications",
								icon: <Bell />,
								onClick: onNotifications,
							},
						]
					: []),
			],
		},
		{
			items: [
				...(onLogout
					? [
							{
								label: "Log out",
								icon: <SignOut />,
								onClick: onLogout,
							},
						]
					: []),
			],
		},
	];

	const groups = menuGroups ?? defaultMenuGroups;
	const filteredGroups = groups.filter((group) => group.items.length > 0);

	return (
		<SidebarMenu>
			<SidebarMenuItem>
				<DropdownMenu>
					<DropdownMenuTrigger
						render={
							<SidebarMenuButton
								className="data-open:bg-sidebar-accent data-open:text-sidebar-accent-foreground"
								size="lg"
								type="button"
							/>
						}
					>
						<Avatar className="rounded-lg" size="sm">
							{user.avatar && <AvatarImage alt={user.name} src={user.avatar} />}
							<AvatarFallback className="rounded-lg">
								{getInitials(user.name)}
							</AvatarFallback>
						</Avatar>
						<div className="grid flex-1 text-left text-sm leading-tight">
							<span className="truncate font-semibold">{user.name}</span>
							<span className="truncate text-xs">{user.email}</span>
						</div>
						<CaretUp className="ml-auto size-4" />
					</DropdownMenuTrigger>
					<DropdownMenuContent
						align="end"
						className="w-[--radix-dropdown-menu-trigger-width] min-w-56 rounded-lg"
						side={isMobile ? "bottom" : "right"}
						sideOffset={4}
					>
						<DropdownMenuGroup>
							<DropdownMenuLabel className="p-0 font-normal">
								<div className="flex items-center gap-2 px-1 py-1.5 text-left text-sm">
									<Avatar className="rounded-lg" size="sm">
										{user.avatar && (
											<AvatarImage alt={user.name} src={user.avatar} />
										)}
										<AvatarFallback className="rounded-lg">
											{getInitials(user.name)}
										</AvatarFallback>
									</Avatar>
									<div className="grid flex-1 text-left text-sm leading-tight">
										<span className="truncate font-semibold">{user.name}</span>
										<span className="truncate text-xs">{user.email}</span>
									</div>
								</div>
							</DropdownMenuLabel>
						</DropdownMenuGroup>
						{filteredGroups.map((group, groupIndex) => {
							const groupKey = group.items[0]?.label ?? `group-${groupIndex}`;
							return (
								<div key={groupKey}>
									{groupIndex > 0 && <DropdownMenuSeparator />}
									{group.items.map((item) => (
										<DropdownMenuItem
											key={item.label}
											onClick={() => {
												void handleMenuAction(item.onClick);
											}}
										>
											{item.icon}
											{item.label}
										</DropdownMenuItem>
									))}
								</div>
							);
						})}
					</DropdownMenuContent>
				</DropdownMenu>
			</SidebarMenuItem>
		</SidebarMenu>
	);
}
