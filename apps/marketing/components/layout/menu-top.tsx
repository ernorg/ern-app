"use client";

import { ArrowUpRight, List } from "@phosphor-icons/react";
import { Navbar } from "@ui/components/marketing/navbar";
import { Logo } from "@ui/components/ui/logo";
import Link from "next/link";
import { usePathname, useSearchParams } from "next/navigation";
import { useLocale, useTranslations } from "next-intl";
import { useTheme } from "next-themes";
import { LocaleSelector } from "@/components/layout/locale-selector";
import { ThemeToggle } from "@/components/layout/theme-toggle";
import { useRouter } from "@/i18n/navigation";
import {
	getLocalizedHomePath,
	getLocalizedPathname,
	isRouteActive,
	type Locale,
	localeNames,
	locales,
	normalizePathname,
	resolveLocale,
} from "@/lib/i18n";

function getLocaleCode(locale: Locale): string {
	if (locale === "pt-pt") return "pt";
	return locale;
}

export default function MenuTop() {
	const locale = resolveLocale(useLocale());
	const t = useTranslations();
	const pathname = usePathname();
	const router = useRouter();
	const searchParams = useSearchParams();
	const { resolvedTheme, setTheme } = useTheme();
	const homePath = getLocalizedHomePath(locale);
	const aboutPath = getLocalizedPathname("about", locale);
	const shareAndEarnPath = getLocalizedPathname("shareAndEarn", locale);
	const newsPath = getLocalizedPathname("news", locale);
	const isHomeActive = pathname
		? normalizePathname(pathname) === normalizePathname(homePath)
		: false;

	function handleLocaleChange(newLocale: string) {
		const typedLocale = newLocale as Locale;
		if (typedLocale === locale) return;

		const routerPathname = pathname ?? "/";
		// Strip the locale prefix to get the base path for next-intl router
		const segments = routerPathname.split("/").filter(Boolean);
		if (segments[0] === locale || locales.includes(segments[0] as Locale)) {
			segments.shift();
		}
		const basePath = `/${segments.join("/")}` || "/";
		const query = searchParams.toString();
		const href = query ? `${basePath}?${query}` : basePath;
		const hash = typeof window !== "undefined" ? window.location.hash : "";
		router.replace(`${href}${hash}`, { locale: typedLocale });
	}

	return (
		<Navbar
			logo={<Logo size="default" />}
			linkComponent={Link}
			logoHref={homePath}
			pathname={pathname ?? "/"}
			onHomeClick={() => window.scrollTo({ top: 0, behavior: "smooth" })}
			navItems={[
				{
					label: t("navigation_home"),
					href: homePath,
					isActive: isHomeActive,
				},
				{
					label: t("navigation_about"),
					href: aboutPath,
					isActive: pathname ? isRouteActive(pathname, "about", locale) : false,
				},
				{
					label: t("components_footer_share_to_earn"),
					href: shareAndEarnPath,
					isActive: pathname
						? isRouteActive(pathname, "shareAndEarn", locale)
						: false,
				},
				{
					label: t("navigation_news"),
					href: newsPath,
					isActive: pathname ? isRouteActive(pathname, "news", locale) : false,
				},
				{
					label: t("components_footer_documentation"),
					href: "https://docs.ern.app",
					isExternal: true,
				},
			]}
			ctaButton={{
				label: t("components_menu_launch_app"),
				href: "https://use.ern.app",
				isExternal: true,
			}}
			themeToggle={<ThemeToggle />}
			onThemeToggle={() =>
				setTheme(resolvedTheme === "dark" ? "light" : "dark")
			}
			isDark={resolvedTheme === "dark"}
			localeSelector={<LocaleSelector />}
			localeItems={locales.map((l) => ({
				code: getLocaleCode(l),
				label: localeNames[l],
				isActive: l === locale,
			}))}
			onLocaleChange={(code) => {
				const mapped = code === "pt" ? "pt-pt" : code;
				handleLocaleChange(mapped);
			}}
			languageLabel={t("common_change_language")}
			darkModeLabel={t("common_dark_mode")}
			lightModeLabel={t("common_light_mode")}
			openMenuLabel={t("common_open_menu")}
			drawerTitle={t("common_navigation")}
			backLabel={t("common_back")}
			externalLinkIcon={
				<span className="ph-icon">
					<ArrowUpRight className="size-3.5" />
				</span>
			}
			menuIcon={
				<span className="ph-icon">
					<List className="size-5" />
				</span>
			}
		/>
	);
}
