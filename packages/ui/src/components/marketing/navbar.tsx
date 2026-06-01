"use client";

import { CaretLeft, CaretRight, Moon, Sun } from "@phosphor-icons/react";
import { DefaultLink } from "@ui/components/marketing/default-link";
import { Eyebrow } from "@ui/components/marketing/eyebrow";
import { Button } from "@ui/components/ui/button";
import {
	Drawer,
	DrawerClose,
	DrawerContent,
	DrawerTitle,
} from "@ui/components/ui/drawer";
import { cn } from "@ui/lib/utils";
import { type ReactNode, useCallback, useEffect, useState } from "react";

interface NavItem {
	label: string;
	href: string;
	isActive?: boolean;
	isExternal?: boolean;
}

interface CtaButton {
	label: string;
	href: string;
	isExternal?: boolean;
}

interface LocaleItem {
	code: string;
	label: string;
	isActive?: boolean;
}

interface NavbarProps {
	logo: ReactNode;
	linkComponent?: React.ComponentType<{
		href: string;
		children?: ReactNode;
		className?: string;
		target?: string;
		rel?: string;
		onClick?: React.MouseEventHandler;
	}>;
	navItems?: NavItem[];
	ctaButton?: CtaButton;
	/** Theme toggle element — used on desktop only */
	themeToggle?: ReactNode;
	/** Callback to toggle theme — used in mobile drawer for full-width tap */
	onThemeToggle?: () => void;
	/** Whether the current theme is dark — controls icon in mobile drawer */
	isDark?: boolean;
	/** Locale selector element — used on desktop only */
	localeSelector?: ReactNode;
	/** Structured locale data — rendered as in-drawer panel on mobile */
	localeItems?: LocaleItem[];
	onLocaleChange?: (code: string) => void;
	languageLabel?: string;
	darkModeLabel?: string;
	lightModeLabel?: string;
	openMenuLabel?: string;
	drawerTitle?: string;
	backLabel?: string;
	externalLinkIcon?: ReactNode;
	menuIcon?: ReactNode;
	closeIcon?: ReactNode;
	/** Href for the logo/home link. Defaults to "/" */
	logoHref?: string;
	onHomeClick?: () => void;
	pathname?: string;
	className?: string;
}

function Navbar({
	logo,
	linkComponent: Link = DefaultLink,
	navItems = [],
	ctaButton,
	themeToggle,
	onThemeToggle,
	isDark,
	localeSelector,
	localeItems,
	onLocaleChange,
	languageLabel = "Language",
	darkModeLabel = "Dark mode",
	lightModeLabel = "Light mode",
	openMenuLabel = "Open menu",
	drawerTitle = "Navigation",
	backLabel = "Back",
	externalLinkIcon,
	menuIcon,
	closeIcon: _,
	logoHref = "/",
	onHomeClick,
	pathname = "/",
	className,
}: NavbarProps) {
	const [isScrolled, setIsScrolled] = useState(false);
	const [isHidden, setIsHidden] = useState(false);
	const [isMobileMenuOpen, setIsMobileMenuOpen] = useState(false);
	const [drawerPanel, setDrawerPanel] = useState<"main" | "language">("main");

	const activeLocale = localeItems?.find((l) => l.isActive);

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

	const handleOpenChange = useCallback((open: boolean) => {
		setIsMobileMenuOpen(open);
		if (!open) {
			// Reset to main panel when drawer closes
			setTimeout(() => setDrawerPanel("main"), 200);
		}
	}, []);

	useEffect(() => {
		if (pathname) {
			handleOpenChange(false);
		}
	}, [pathname, handleOpenChange]);

	const handleHomeClick = (e: React.MouseEvent) => {
		// Allow modifier clicks (Ctrl/Cmd/Shift) to open in new tab
		if (e.metaKey || e.ctrlKey || e.shiftKey || e.altKey || e.button !== 0)
			return;
		if (pathname === logoHref && onHomeClick) {
			e.preventDefault();
			onHomeClick();
		}
	};

	return (
		<>
			<header
				className={cn(
					"sticky top-0 z-[10000]",
					"transition-[translate,background-color] duration-500 ease-[cubic-bezier(0.16,1,0.3,1)]",
					isHidden && !isMobileMenuOpen ? "-translate-y-full" : "translate-y-0",
					isScrolled ? "bg-background/80 backdrop-blur-lg" : "bg-transparent",
					className,
				)}
			>
				<div className="container relative flex items-center justify-between py-3 md:py-4">
					<Link className="shrink-0" href={logoHref} onClick={handleHomeClick}>
						{logo}
					</Link>

					<nav
						aria-label="Main navigation"
						className="absolute left-1/2 hidden -translate-x-1/2 items-center gap-x-8 lg:flex"
					>
						{navItems.map((item) => (
							<Link
								className={cn(
									"relative text-sm transition-colors duration-200",
									item.isActive
										? "font-medium text-foreground"
										: "text-muted-foreground hover:text-foreground",
									item.isExternal && "flex items-center gap-x-1.5",
								)}
								href={item.href}
								key={item.href}
								rel={item.isExternal ? "noopener noreferrer" : undefined}
								target={item.isExternal ? "_blank" : undefined}
							>
								{item.label}
								{item.isActive && (
									<span className="absolute bottom-[-0.45rem] left-1/2 size-1 -translate-x-1/2 rounded-[1px] bg-primary" />
								)}
								{item.isExternal && externalLinkIcon}
							</Link>
						))}
					</nav>

					<div className="flex items-center gap-x-4">
						<div className="hidden items-center gap-x-4 lg:flex">
							{themeToggle}
							{localeSelector}
						</div>
						{ctaButton && (
							<Button
								colorScheme="secondary"
								size="sm"
								variant="soft"
								render={
									<Link
										href={ctaButton.href}
										rel={
											ctaButton.isExternal ? "noopener noreferrer" : undefined
										}
										target={ctaButton.isExternal ? "_blank" : undefined}
									/>
								}
							>
								{ctaButton.label}
							</Button>
						)}

						<button
							aria-label={openMenuLabel}
							className="flex size-10 items-center justify-center rounded-lg text-muted-foreground transition-colors hover:bg-accent hover:text-foreground lg:hidden"
							onClick={() => setIsMobileMenuOpen(true)}
							type="button"
						>
							{menuIcon}
						</button>
					</div>
				</div>
			</header>

			{/* Mobile drawer — bottom sheet with sliding panels */}
			<Drawer open={isMobileMenuOpen} onOpenChange={handleOpenChange}>
				<DrawerContent className="px-0 pb-6">
					<DrawerTitle className="sr-only">{drawerTitle}</DrawerTitle>

					{drawerPanel === "main" ? (
						<>
							{/* Nav links */}
							<nav
								aria-label="Mobile navigation"
								className="flex flex-col gap-y-0.5 px-3 pt-2"
							>
								{navItems.map((item) => (
									<DrawerClose key={item.href} asChild>
										<Link
											className={cn(
												"relative flex items-center rounded-lg px-4 py-3.5 text-base transition-colors",
												item.isActive
													? "bg-foreground/5 font-medium text-foreground"
													: "text-muted-foreground hover:bg-foreground/5 hover:text-foreground",
												item.isExternal && "gap-x-2",
											)}
											href={item.href}
											rel={item.isExternal ? "noopener noreferrer" : undefined}
											target={item.isExternal ? "_blank" : undefined}
										>
											{item.isActive && (
												<span className="absolute left-1.5 top-1/2 h-5 w-[3px] -translate-y-1/2 rounded-full bg-primary" />
											)}
											{item.label}
											{item.isExternal && externalLinkIcon}
										</Link>
									</DrawerClose>
								))}
							</nav>

							{/* Utilities */}
							<div className="mt-4 flex flex-col gap-0.5 px-3">
								{onThemeToggle && (
									<button
										type="button"
										onClick={onThemeToggle}
										className="flex items-center justify-between rounded-lg px-4 py-3.5 text-left transition-colors hover:bg-foreground/5"
									>
										<Eyebrow as="span" size="sm">
											{isDark ? darkModeLabel : lightModeLabel}
										</Eyebrow>
										<span className="ph-icon text-muted-foreground">
											{isDark ? (
												<Sun className="size-5" />
											) : (
												<Moon className="size-5" />
											)}
										</span>
									</button>
								)}

								{localeItems && localeItems.length > 0 && (
									<button
										type="button"
										onClick={() => setDrawerPanel("language")}
										className="flex items-center justify-between rounded-lg px-4 py-3.5 text-left transition-colors hover:bg-foreground/5"
									>
										<Eyebrow as="span" size="sm">
											{languageLabel}
										</Eyebrow>
										<span className="flex items-center gap-1 text-muted-foreground">
											<span className="font-mono text-xs uppercase">
												{activeLocale?.code ?? "en"}
											</span>
											<CaretRight className="size-3.5" weight="bold" />
										</span>
									</button>
								)}
							</div>

							{/* CTA */}
							{ctaButton && (
								<div className="mt-4 px-7">
									<DrawerClose asChild>
										<Button
											colorScheme="secondary"
											size="lg"
											variant="solid"
											className="w-full"
											render={
												<Link
													href={ctaButton.href}
													rel={
														ctaButton.isExternal
															? "noopener noreferrer"
															: undefined
													}
													target={ctaButton.isExternal ? "_blank" : undefined}
												/>
											}
										>
											{ctaButton.label}
										</Button>
									</DrawerClose>
								</div>
							)}
						</>
					) : (
						<>
							{/* Language panel — rendered only when active */}
							<div className="px-3 pt-1">
								<button
									type="button"
									onClick={() => setDrawerPanel("main")}
									className="flex items-center gap-1.5 rounded-lg px-3 py-2.5 text-sm text-muted-foreground transition-colors hover:bg-foreground/5 hover:text-foreground"
								>
									<CaretLeft className="size-3.5" weight="bold" />
									{backLabel}
								</button>
							</div>

							<div className="px-7 pb-3 pt-2">
								<span className="font-display text-lg font-medium tracking-tight text-foreground">
									{languageLabel}
								</span>
							</div>

							<nav className="flex flex-col gap-y-0.5 px-3">
								{localeItems?.map((locale) => (
									<button
										key={locale.code}
										type="button"
										onClick={() => {
											onLocaleChange?.(locale.code);
											handleOpenChange(false);
										}}
										className={cn(
											"flex items-center gap-3 rounded-lg px-4 py-3 text-left transition-colors",
											locale.isActive
												? "bg-foreground/5 font-medium text-foreground"
												: "text-muted-foreground hover:bg-foreground/5 hover:text-foreground",
										)}
									>
										<span className="w-10 shrink-0 font-mono text-xs uppercase">
											{locale.code}
										</span>
										<span className="text-sm">{locale.label}</span>
									</button>
								))}
							</nav>
						</>
					)}
				</DrawerContent>
			</Drawer>
		</>
	);
}

export {
	Navbar,
	type NavbarProps,
	type NavItem,
	type CtaButton,
	type LocaleItem,
};
