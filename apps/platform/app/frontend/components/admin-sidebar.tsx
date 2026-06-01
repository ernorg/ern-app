"use client";

import { Link, router, usePage } from "@inertiajs/react";
import {
	ArrowSquareOut,
	BookOpen,
	CaretDown,
	CaretRight,
	FileCode,
	GithubLogo,
	Globe,
	House,
	List,
	SignOut,
	SquaresFour,
	X,
} from "@phosphor-icons/react";
import { useCallback, useEffect, useState } from "react";
import { Button } from "ui";
import type {
	AdminSidebarNavTranslations,
	AdminTranslations,
} from "@/lib/types";
import { cn } from "@/lib/utils";

type NavItemKey = keyof AdminSidebarNavTranslations;

interface NavItem {
	href?: string;
	key: NavItemKey;
	children?: NavItem[];
	external?: boolean;
	adminOnly?: boolean;
	hideInProduction?: boolean;
}

interface CurrentUser {
	id: number;
	email: string;
	name: string | null;
	avatar_url: string | null;
}

const adminNavItems: NavItem[] = [
	{ href: "/admin", key: "stats" },
	{ href: "/admin/team", key: "team", adminOnly: true },
	{ href: "/admin/alerts", key: "alerts", adminOnly: true },
	{ href: "/admin/translations", key: "translations" },
	{ href: "/admin/wallets", key: "wallets" },
	{
		key: "ern_contracts",
		children: [
			{ href: "/admin/contracts", key: "contracts" },
			{ href: "/admin/events", key: "events" },
			{ href: "/admin/contract/harvests", key: "harvests" },
		],
	},
	{
		key: "reward_contract",
		children: [
			{ href: "/admin/referrals", key: "referrals" },
			{ href: "/admin/referral-rewards", key: "rewards" },
			{ href: "/admin/reward-contract/allocations", key: "allocations" },
		],
	},
	{
		key: "settings",
		adminOnly: true,
		children: [
			{ href: "/admin/configs", key: "configs", adminOnly: true },
			{ href: "/admin/audit", key: "audit", adminOnly: true },
			{
				href: "/admin/testnet",
				key: "testnet",
				adminOnly: true,
				hideInProduction: true,
			},
			{ href: "/admin/jobs", key: "jobs", external: true },
			{
				href: "/admin/maintenance_tasks",
				key: "maintenance_tasks",
				external: true,
			},
		],
	},
];

function NavChildItem({
	child,
	isActive,
	getLabel,
	onNavigate,
}: {
	child: NavItem;
	isActive: boolean;
	getLabel: (key: NavItemKey) => string;
	onNavigate: () => void;
}) {
	if (child.external) {
		return (
			<Button
				render={
					<a href={child.href || "#"} onClick={onNavigate}>
						{getLabel(child.key)}
					</a>
				}
				className={cn(
					"w-full justify-start font-medium text-sm transition-colors",
					isActive
						? "bg-muted text-foreground"
						: "text-muted-foreground hover:bg-card-hover hover:text-foreground",
				)}
				variant="ghost"
				size="sm"
			>
				{getLabel(child.key)}
			</Button>
		);
	}

	return (
		<Button
			render={<Link href={child.href || "#"} onClick={onNavigate} />}
			className={cn(
				"w-full justify-start font-medium text-sm transition-colors",
				isActive
					? "bg-muted text-foreground"
					: "text-muted-foreground hover:bg-card-hover hover:text-foreground",
			)}
			variant="ghost"
			size="sm"
		>
			{getLabel(child.key)}
		</Button>
	);
}

function UserProfileCard({ user }: { user: CurrentUser }) {
	return (
		<Link href={`/admin/team/${user.id}`}>
			<div className="flex cursor-pointer items-center gap-3 rounded-lg border border-border bg-card px-3 py-2.5 transition-colors hover:bg-card-hover hover:shadow-card-hover">
				{user.avatar_url ? (
					<img
						alt={user.name ?? user.email}
						className="h-8 w-8 shrink-0 rounded-full"
						height={32}
						referrerPolicy="no-referrer"
						src={user.avatar_url}
						width={32}
					/>
				) : (
					<div className="flex h-8 w-8 shrink-0 items-center justify-center rounded-full bg-muted font-medium text-muted-foreground text-xs">
						{(user.name ?? user.email).charAt(0).toUpperCase()}
					</div>
				)}
				<div className="min-w-0 flex-1">
					{user.name && (
						<p className="truncate font-medium text-sm leading-tight">
							{user.name}
						</p>
					)}
					<p className="truncate text-muted-foreground text-xs">{user.email}</p>
				</div>
			</div>
		</Link>
	);
}

export function AdminSidebar({
	translations,
}: {
	translations: AdminTranslations;
}) {
	const page = usePage<{
		current_user?: CurrentUser;
		admin?: boolean;
		is_production?: boolean;
	}>();
	const user = page.props.current_user;
	const isAdmin = page.props.admin === true;
	const isProduction = page.props.is_production === true;
	const pathname =
		typeof window !== "undefined"
			? window.location.pathname + window.location.search
			: page.url;
	const [mobileMenuOpen, setMobileMenuOpen] = useState(false);
	const [expandedMenus, setExpandedMenus] = useState<Set<NavItemKey>>(
		() => new Set<NavItemKey>(),
	);

	const t = translations.admin_sidebar;

	const getLabel = (key: NavItemKey) => t?.nav[key] ?? key;

	const toggleMenu = (key: NavItemKey) => {
		const newExpanded = new Set(expandedMenus);
		if (newExpanded.has(key)) {
			newExpanded.delete(key);
		} else {
			newExpanded.add(key);
		}
		setExpandedMenus(newExpanded);
	};

	const isItemActive = useCallback(
		(item: NavItem): boolean => {
			const currentPath = pathname.split("?")[0];
			if (item.href) {
				if (item.href === "/admin") {
					return currentPath === "/admin" || currentPath === "/admin/";
				}
				return currentPath.startsWith(item.href);
			}
			if (item.children) {
				return item.children.some((child) => isItemActive(child));
			}
			return false;
		},
		[pathname],
	);

	useEffect(() => {
		for (const item of adminNavItems) {
			if (item.children && isItemActive(item) && !expandedMenus.has(item.key)) {
				setExpandedMenus((prev) => new Set(prev).add(item.key));
			}
		}
	}, [expandedMenus, isItemActive]);

	return (
		<>
			{/* Mobile menu button */}
			<div className="fixed top-4 left-4 z-50 md:hidden">
				<Button
					className="h-9 w-9 p-0"
					onClick={() => setMobileMenuOpen(!mobileMenuOpen)}
					size="sm"
					variant="soft"
				>
					{mobileMenuOpen ? (
						<X className="size-5" />
					) : (
						<List className="size-5" />
					)}
				</Button>
			</div>

			{/* Mobile overlay */}
			{mobileMenuOpen && (
				<button
					aria-label="Close menu"
					className="fixed inset-0 z-40 bg-background/80 backdrop-blur-sm md:hidden"
					onClick={() => setMobileMenuOpen(false)}
					type="button"
				/>
			)}

			{/* Sidebar */}
			<aside
				className={cn(
					"fixed top-0 left-0 z-40 h-full w-64 border-border border-r bg-background transition-transform duration-300 md:translate-x-0",
					mobileMenuOpen
						? "translate-x-0"
						: "-translate-x-full md:translate-x-0",
				)}
			>
				<div className="flex h-full flex-col">
					{/* Logo/Branding */}
					<div className="border-border border-b p-6">
						<div className="flex items-center gap-3">
							<img
								alt="Ern"
								className="w-[60px]"
								height={20}
								src="/images/ern-logo.svg"
								width={60}
							/>
							<p className="text-muted-foreground text-xs">{t?.admin_area}</p>
						</div>
					</div>

					{/* Navigation */}
					<nav className="flex-1 space-y-1 overflow-y-auto p-4">
						{adminNavItems.map((item) => {
							if (item.adminOnly && !isAdmin) {
								return null;
							}
							if (item.hideInProduction && isProduction) {
								return null;
							}

							const visibleChildren = item.children?.filter(
								(child) =>
									(!child.adminOnly || isAdmin) &&
									(!child.hideInProduction || !isProduction),
							);
							const hasChildren = visibleChildren && visibleChildren.length > 0;
							const isExpanded = expandedMenus.has(item.key);
							const isActive = isItemActive(item);

							if (hasChildren) {
								return (
									<div className="space-y-1" key={item.key}>
										<Button
											className={cn(
												"w-full justify-between font-medium text-sm transition-colors",
												isActive
													? "bg-muted text-foreground"
													: "text-muted-foreground hover:bg-card-hover hover:text-foreground",
											)}
											onClick={() => toggleMenu(item.key)}
											variant="ghost"
											size="sm"
										>
											<span>{getLabel(item.key)}</span>
											{isExpanded ? (
												<CaretDown className="size-4" />
											) : (
												<CaretRight className="size-4" />
											)}
										</Button>
										{isExpanded && (
											<div className="ml-4 space-y-1 border-border border-l pl-2">
												{visibleChildren?.map((child) => (
													<NavChildItem
														child={child}
														getLabel={getLabel}
														isActive={isItemActive(child)}
														key={child.href || child.key}
														onNavigate={() => setMobileMenuOpen(false)}
													/>
												))}
											</div>
										)}
									</div>
								);
							}

							return (
								<Button
									key={item.href || item.key}
									render={
										<Link
											href={item.href || "#"}
											onClick={() => setMobileMenuOpen(false)}
										/>
									}
									className={cn(
										"w-full justify-start font-medium text-sm transition-colors",
										isActive
											? "bg-muted text-foreground"
											: "text-muted-foreground hover:bg-card-hover hover:text-foreground",
									)}
									variant="ghost"
									size="sm"
								>
									{getLabel(item.key)}
								</Button>
							);
						})}
					</nav>

					{/* Bottom section */}
					<div className="space-y-3 border-border border-t p-4">
						{/* Quick links */}
						<Button
							render={
								<a
									href="https://ern.app"
									rel="noopener noreferrer"
									target="_blank"
								>
									Marketing
								</a>
							}
							className="w-full justify-start gap-2 text-muted-foreground hover:text-foreground"
							variant="ghost"
							size="sm"
						>
							<Globe className="size-4" />
							{t?.links?.marketing}
							<ArrowSquareOut className="ml-auto size-3 opacity-50" />
						</Button>
						<Button
							render={
								<a href="/" rel="noopener noreferrer" target="_blank">
									Ern
								</a>
							}
							className="w-full justify-start gap-2"
							variant="soft"
							size="sm"
						>
							<House className="size-4" />
							{t?.links?.ern_site}
							<ArrowSquareOut className="ml-auto size-3 opacity-50" />
						</Button>
						<Button
							render={
								<a
									href="https://docs.ern.app/"
									rel="noopener noreferrer"
									target="_blank"
								>
									Docs
								</a>
							}
							className="w-full justify-start gap-2 text-muted-foreground hover:text-foreground"
							variant="ghost"
							size="sm"
						>
							<BookOpen className="size-4" />
							{t?.links?.docs}
							<ArrowSquareOut className="ml-auto size-3 opacity-50" />
						</Button>
						<Button
							render={
								<a
									href="https://use.ern.app/api/public/v1/docs"
									rel="noopener noreferrer"
									target="_blank"
								>
									Dev docs
								</a>
							}
							className="w-full justify-start gap-2 text-muted-foreground hover:text-foreground"
							variant="ghost"
							size="sm"
						>
							<FileCode className="size-4" />
							{t?.links?.dev_docs}
							<ArrowSquareOut className="ml-auto size-3 opacity-50" />
						</Button>
						<Button
							render={
								<a
									href="https://github.com/ernorg"
									rel="noopener noreferrer"
									target="_blank"
								>
									GitHub
								</a>
							}
							className="w-full justify-start gap-2 text-muted-foreground hover:text-foreground"
							variant="ghost"
							size="sm"
						>
							<GithubLogo className="size-4" />
							{t?.links?.github}
							<ArrowSquareOut className="ml-auto size-3 opacity-50" />
						</Button>
						<Button
							render={
								<a
									href="https://cms.ern.app/"
									rel="noopener noreferrer"
									target="_blank"
								>
									CMS
								</a>
							}
							className="w-full justify-start gap-2 text-muted-foreground hover:text-foreground"
							variant="ghost"
							size="sm"
						>
							<SquaresFour className="size-4" />
							{t?.links?.cms}
							<ArrowSquareOut className="ml-auto size-3 opacity-50" />
						</Button>

						{/* Current user */}
						{user && <UserProfileCard user={user} />}

						{/* Logout */}
						<Button
							className="w-full justify-start gap-2 text-muted-foreground hover:text-foreground"
							data-admin-allowed
							onClick={() => {
								router.post("/logout");
								setMobileMenuOpen(false);
							}}
							variant="ghost"
							size="sm"
						>
							<SignOut className="size-4" />
							Logout
						</Button>
					</div>
				</div>
			</aside>
		</>
	);
}
