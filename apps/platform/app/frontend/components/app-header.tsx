"use client";

import { Link, usePage } from "@inertiajs/react";
import {
	ArrowUpRight,
	CaretLeft,
	CaretRight,
	List,
	Moon,
	Sun,
} from "@phosphor-icons/react";
import { useEffect, useMemo, useState } from "react";
import { Drawer, DrawerClose, DrawerContent, DrawerTitle } from "ui";
import { Logo } from "ui/logo";
import { useAccount } from "wagmi";
import { ConnectButton } from "@/components/connect-button";
import { LocaleSelector } from "@/components/locale-selector";
import { useTheme } from "@/components/theme-provider";
import { ThemeToggle } from "@/components/theme-toggle";
import { localizedPath } from "@/lib/locale";
import type { CommonTranslations, SharedProps } from "@/lib/types";
import { cn } from "@/lib/utils";

function stripLocaleFromPath(url: string, locales: string[]) {
	const [rawPath = "/"] = url.split("?");
	const parts = rawPath.split("/").filter(Boolean);
	const first = parts[0]?.toLowerCase();
	const localeSet = new Set(locales.map((locale) => locale.toLowerCase()));

	if (first && localeSet.has(first)) {
		const remainder = `/${parts.slice(1).join("/")}`;
		return remainder === "/" ? "/" : remainder;
	}

	return rawPath === "" ? "/" : rawPath;
}

interface AppHeaderProps {
	translations: CommonTranslations;
}

export function AppHeader({ translations }: AppHeaderProps) {
	const page = usePage<SharedProps & { frontend_v2?: boolean }>();
	const currentLocale = page.props.current_locale ?? "en";
	const availableLocales = page.props.available_locales ?? [];
	const frontendV2 = page.props.frontend_v2 ?? false;
	const localeSwitcherEnabled = page.props.locale_switcher_enabled ?? false;
	const { isConnected } = useAccount();
	const { resolvedTheme, setTheme } = useTheme();
	const localeCodes = availableLocales.map((locale) => locale.code);
	const currentPathWithoutLocale = stripLocaleFromPath(page.url, localeCodes);

	const [isScrolled, setIsScrolled] = useState(false);
	const [isHidden, setIsHidden] = useState(false);
	const [drawerOpen, setDrawerOpen] = useState(false);
	const [drawerPanel, setDrawerPanel] = useState<"main" | "language">("main");

	const swapsEnabled = page.props.ramp_swaps_enabled ?? false;
	const buyEnabled = page.props.ramp_buy_enabled ?? true;
	const sellEnabled = page.props.ramp_sell_enabled ?? true;
	const bridgeEnabled = page.props.bridge_enabled ?? true;
	const buyOrSellEnabled = buyEnabled || sellEnabled;

	const isDark = resolvedTheme === "dark";

	const navItems = useMemo(() => {
		const items: {
			href: string;
			basePath: string;
			label: string;
			isExternal?: boolean;
		}[] = [];

		if (frontendV2) {
			items.push(
				{
					href: localizedPath("/portfolio", currentLocale),
					basePath: "/portfolio",
					label: translations.navigation.portfolio,
				},
				{
					href: localizedPath("/vaults", currentLocale),
					basePath: "/vaults",
					label: translations.navigation.vaults,
				},
			);
		} else {
			items.push({
				href: localizedPath("/", currentLocale),
				basePath: "/",
				label: translations.navigation.dashboard,
			});
		}

		if (swapsEnabled) {
			if (buyOrSellEnabled && bridgeEnabled) {
				items.push({
					href: localizedPath("/swaps", currentLocale),
					basePath: "/swaps",
					label: translations.navigation.swaps,
				});
			} else if (buyOrSellEnabled) {
				items.push({
					href: localizedPath("/swaps", currentLocale),
					basePath: "/swaps",
					label: translations.navigation.buy_sell,
				});
			} else if (bridgeEnabled) {
				items.push({
					href: `${localizedPath("/swaps", currentLocale)}?tab=bridge`,
					basePath: "/swaps",
					label: translations.navigation.bridge,
				});
			}
		}

		items.push(
			{
				href: localizedPath("/share", currentLocale),
				basePath: "/share",
				label: translations.navigation.share_to_earn,
			},
			{
				href: "https://docs.ern.app",
				basePath: "__external__",
				label: translations.navigation.docs,
				isExternal: true,
			},
		);

		return items;
	}, [
		currentLocale,
		translations,
		swapsEnabled,
		buyOrSellEnabled,
		bridgeEnabled,
		frontendV2,
	]);

	const marketingUrl =
		(page.props.marketing_url as string)?.trim() || "https://ern.app";
	const logoHref = marketingUrl;

	const isNavItemActive = (basePath: string) => {
		if (basePath === "__external__") return false;
		if (
			frontendV2 &&
			basePath === "/portfolio" &&
			(currentPathWithoutLocale === "/" ||
				currentPathWithoutLocale === "/dashboard")
		) {
			return true;
		}
		return (
			currentPathWithoutLocale === basePath ||
			currentPathWithoutLocale.startsWith(`${basePath}/`)
		);
	};

	// Auto-hide on scroll down, show on scroll up
	useEffect(() => {
		let lastScrollY = window.scrollY;
		let accumulatedDelta = 0;
		const SCROLL_DELTA = 400;

		const handleScroll = () => {
			const currentScrollY = window.scrollY;
			const delta = currentScrollY - lastScrollY;

			setIsScrolled(currentScrollY > 20);

			if (currentScrollY <= 60) {
				setIsHidden(false);
				accumulatedDelta = 0;
			} else {
				if (Math.sign(delta) !== Math.sign(accumulatedDelta)) {
					accumulatedDelta = delta;
				} else {
					accumulatedDelta += delta;
				}

				if (accumulatedDelta > SCROLL_DELTA) {
					setIsHidden(true);
				} else if (accumulatedDelta < -16) {
					setIsHidden(false);
				}
			}

			lastScrollY = currentScrollY;
		};
		window.addEventListener("scroll", handleScroll, { passive: true });
		handleScroll();
		return () => window.removeEventListener("scroll", handleScroll);
	}, []);

	function handleDrawerOpenChange(open: boolean) {
		setDrawerOpen(open);
		if (!open) {
			setTimeout(() => setDrawerPanel("main"), 200);
		}
	}

	function handleLocaleChange(code: string) {
		if (code === currentLocale) return;
		const [rawPath = "/", rawQuery] = page.url.split("?");
		const parts = rawPath.split("/").filter(Boolean);
		const localeSet = new Set(localeCodes.map((l) => l.toLowerCase()));
		if (parts[0] && localeSet.has(parts[0].toLowerCase())) {
			parts.shift();
		}
		const basePath = `/${parts.join("/")}` || "/";
		const nextPath = localizedPath(basePath, code);
		const query = rawQuery ? `?${rawQuery}` : "";
		window.location.assign(`${nextPath}${query}`);
	}

	const showLocales = localeSwitcherEnabled && availableLocales.length > 1;

	return (
		<>
			<header
				className={cn(
					"sticky top-0 z-[10000]",
					"transition-[translate,background-color] duration-500 ease-[cubic-bezier(0.16,1,0.3,1)]",
					isHidden && !drawerOpen ? "-translate-y-full" : "translate-y-0",
					isScrolled ? "bg-background/80 backdrop-blur-lg" : "bg-transparent",
				)}
			>
				<div className="relative mx-auto flex w-full max-w-7xl items-center justify-between px-3 py-3 sm:px-6 md:py-4 lg:px-8">
					{/* Logo */}
					<a href={logoHref} className="shrink-0 cursor-pointer">
						<Logo size="sm" />
					</a>

					{/* Desktop Navigation — Centered */}
					<nav
						aria-label="Main navigation"
						className="absolute left-1/2 hidden -translate-x-1/2 items-center gap-x-8 lg:flex"
					>
						{navItems.map((item) => {
							const active = isNavItemActive(item.basePath);
							const linkProps = item.isExternal
								? {
										target: "_blank" as const,
										rel: "noopener noreferrer",
									}
								: {};
							const LinkEl = item.isExternal ? "a" : Link;
							return (
								<LinkEl
									key={item.href}
									href={item.href}
									aria-current={active ? "page" : undefined}
									className={cn(
										"relative text-sm transition-colors duration-200",
										active
											? "font-medium text-foreground"
											: "text-muted-foreground hover:text-foreground",
										item.isExternal && "flex items-center gap-x-1.5",
									)}
									{...linkProps}
								>
									{item.label}
									{active && (
										<span className="absolute bottom-[-0.45rem] left-1/2 size-1 -translate-x-1/2 rounded-[1px] bg-primary" />
									)}
									{item.isExternal && (
										<span className="ph-icon">
											<ArrowUpRight className="size-3.5" />
										</span>
									)}
								</LinkEl>
							);
						})}
					</nav>

					{/* Right side */}
					<div className="flex items-center gap-x-4">
						<div className="hidden items-center gap-x-4 lg:flex">
							<ThemeToggle />
							<LocaleSelector />
						</div>
						<div className="flex items-center gap-2">
							{isConnected && (
								<div className="size-2 shrink-0 rounded-full bg-success" />
							)}
							<ConnectButton translations={translations.navigation} />
						</div>

						{/* Mobile hamburger */}
						<button
							aria-label="Open menu"
							className="flex size-10 items-center justify-center rounded-lg text-muted-foreground transition-colors hover:bg-accent hover:text-foreground lg:hidden"
							onClick={() => setDrawerOpen(true)}
							type="button"
						>
							<span className="ph-icon">
								<List className="size-5" />
							</span>
						</button>
					</div>
				</div>
			</header>

			{/* Mobile drawer — bottom sheet */}
			<Drawer open={drawerOpen} onOpenChange={handleDrawerOpenChange}>
				<DrawerContent className="px-0 pb-6">
					<DrawerTitle className="sr-only">Navigation menu</DrawerTitle>

					{drawerPanel === "main" ? (
						<>
							{/* Nav links */}
							<nav
								aria-label="Mobile navigation"
								className="flex flex-col gap-y-0.5 px-3 pt-2"
							>
								{navItems.map((item) => {
									const active = isNavItemActive(item.basePath);
									if (item.isExternal) {
										return (
											<a
												key={item.href}
												href={item.href}
												target="_blank"
												rel="noopener noreferrer"
												className="relative flex items-center gap-1.5 rounded-lg px-4 py-3.5 text-base text-muted-foreground transition-colors hover:bg-foreground/5 hover:text-foreground"
											>
												{item.label}
												<ArrowUpRight className="size-3.5" />
											</a>
										);
									}
									return (
										<DrawerClose key={item.href} asChild>
											<Link
												href={item.href}
												aria-current={active ? "page" : undefined}
												className={cn(
													"relative flex items-center rounded-lg px-4 py-3.5 text-base transition-colors",
													active
														? "bg-foreground/5 font-medium text-foreground"
														: "text-muted-foreground hover:bg-foreground/5 hover:text-foreground",
												)}
											>
												{active && (
													<span className="absolute left-1.5 top-1/2 h-5 w-[3px] -translate-y-1/2 rounded-full bg-primary" />
												)}
												{item.label}
											</Link>
										</DrawerClose>
									);
								})}
							</nav>

							{/* Utilities */}
							<div className="mt-4 flex flex-col gap-0.5 px-3">
								<button
									type="button"
									onClick={() => setTheme(isDark ? "light" : "dark")}
									className="flex items-center justify-between rounded-lg px-4 py-3.5 text-left transition-colors hover:bg-foreground/5"
								>
									<span className="font-mono text-xs uppercase tracking-[0.12em] text-muted-foreground">
										{isDark ? "Dark mode" : "Light mode"}
									</span>
									<span className="ph-icon text-muted-foreground">
										{isDark ? (
											<Sun className="size-5" />
										) : (
											<Moon className="size-5" />
										)}
									</span>
								</button>

								{showLocales && (
									<button
										type="button"
										onClick={() => setDrawerPanel("language")}
										className="flex items-center justify-between rounded-lg px-4 py-3.5 text-left transition-colors hover:bg-foreground/5"
									>
										<span className="font-mono text-xs uppercase tracking-[0.12em] text-muted-foreground">
											Language
										</span>
										<span className="flex items-center gap-1 text-muted-foreground">
											<span className="font-mono text-xs uppercase">
												{currentLocale}
											</span>
											<CaretRight className="size-3.5" weight="bold" />
										</span>
									</button>
								)}
							</div>
						</>
					) : (
						<>
							{/* Language panel */}
							<div className="px-3 pt-1">
								<button
									type="button"
									onClick={() => setDrawerPanel("main")}
									className="flex items-center gap-1.5 rounded-lg px-3 py-2.5 text-sm text-muted-foreground transition-colors hover:bg-foreground/5 hover:text-foreground"
								>
									<CaretLeft className="size-3.5" weight="bold" />
									Back
								</button>
							</div>

							<div className="px-7 pb-3 pt-2">
								<span className="font-display text-lg font-medium tracking-tight text-foreground">
									Language
								</span>
							</div>

							<nav className="flex flex-col gap-y-0.5 px-3">
								{availableLocales.map((locale) => {
									const isActive = locale.code === currentLocale;
									return (
										<button
											key={locale.code}
											type="button"
											onClick={() => {
												handleLocaleChange(locale.code);
												handleDrawerOpenChange(false);
											}}
											className={cn(
												"flex items-center gap-3 rounded-lg px-4 py-3 text-left transition-colors",
												isActive
													? "bg-foreground/5 font-medium text-foreground"
													: "text-muted-foreground hover:bg-foreground/5 hover:text-foreground",
											)}
										>
											<span className="w-10 shrink-0 font-mono text-xs uppercase">
												{locale.code}
											</span>
											<span className="text-sm">{locale.label}</span>
										</button>
									);
								})}
							</nav>
						</>
					)}
				</DrawerContent>
			</Drawer>
		</>
	);
}
