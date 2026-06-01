import {
	DEFAULT_LOCALE,
	LOCALE_LANGUAGE_TAGS,
	LOCALE_NAMES,
	LOCALE_OPEN_GRAPH_TAGS,
	RTL_LOCALES,
	SUPPORTED_LOCALES,
	type SupportedLocale,
} from "shared";

export const locales = SUPPORTED_LOCALES;

export type Locale = SupportedLocale;

export const defaultLocale: Locale = DEFAULT_LOCALE;

export const rtlLocales: Locale[] = locales.filter((locale) =>
	RTL_LOCALES.has(locale),
);

const localeAliases: Record<string, Locale> = {
	pt: "pt-pt",
	"pt-pt": "pt-pt",
	"pt-br": "pt-br",
};

function normalizeLocaleInput(locale: string): string {
	return locale.trim().toLowerCase().replaceAll("_", "-");
}

export const localeNames: Record<Locale, string> = LOCALE_NAMES;

const localeLanguageTags: Record<Locale, string> = LOCALE_LANGUAGE_TAGS;

const localeOpenGraphTags: Record<Locale, string> = LOCALE_OPEN_GRAPH_TAGS;

export type StaticRouteKey =
	| "about"
	| "shareAndEarn"
	| "privacyPolicy"
	| "terms"
	| "news";

const englishStaticRouteSegments: Record<StaticRouteKey, string> = {
	about: "about-ern",
	shareAndEarn: "share-and-earn",
	privacyPolicy: "privacy-policy",
	terms: "terms",
	news: "news",
};

const englishRouteBySegment: Record<string, StaticRouteKey> = {
	[englishStaticRouteSegments.about]: "about",
	[englishStaticRouteSegments.shareAndEarn]: "shareAndEarn",
	[englishStaticRouteSegments.privacyPolicy]: "privacyPolicy",
	[englishStaticRouteSegments.terms]: "terms",
	[englishStaticRouteSegments.news]: "news",
};

function normalizeSegment(segment: string): string {
	try {
		return decodeURIComponent(segment).toLowerCase();
	} catch {
		return segment.toLowerCase();
	}
}

export function isValidLocale(locale: string): locale is Locale {
	const normalizedLocale = normalizeLocaleInput(locale);
	return locales.includes(normalizedLocale as Locale);
}

export function resolveLocale(locale: string | undefined): Locale {
	if (locale) {
		const normalizedLocale = normalizeLocaleInput(locale);
		const aliasedLocale = localeAliases[normalizedLocale];

		if (aliasedLocale) {
			return aliasedLocale;
		}

		if (isValidLocale(normalizedLocale)) {
			return normalizedLocale;
		}
	}

	return defaultLocale;
}

export function isRtlLocale(locale: Locale): boolean {
	return rtlLocales.includes(locale);
}

export function getDirection(locale: Locale): "ltr" | "rtl" {
	return isRtlLocale(locale) ? "rtl" : "ltr";
}

export function getLanguageTag(locale: Locale): string {
	return localeLanguageTags[locale];
}

export function getOpenGraphLocale(locale: Locale): string {
	return localeOpenGraphTags[locale];
}

export function getLocaleFromPathname(pathname: string): Locale {
	const firstSegment = pathname.split("/").filter(Boolean)[0]?.toLowerCase();
	if (
		firstSegment &&
		isValidLocale(firstSegment) &&
		firstSegment !== defaultLocale
	) {
		return firstSegment;
	}
	return defaultLocale;
}

export function getLocalizedHomePath(locale: Locale): string {
	return locale === defaultLocale ? "/" : `/${locale}`;
}

export function getStaticRouteSegment(
	route: StaticRouteKey,
	_locale: Locale,
): string {
	return englishStaticRouteSegments[route];
}

export function getLocalizedPathname(
	route: StaticRouteKey,
	locale: Locale,
): string {
	const segment = getStaticRouteSegment(route, locale);
	return locale === defaultLocale ? `/${segment}` : `/${locale}/${segment}`;
}

export function getLocalizedNewsArticlePath(
	slug: string,
	locale: Locale,
): string {
	const newsPath = getLocalizedPathname("news", locale);
	return `${newsPath}/${slug}`;
}

export function getRouteByEnglishSegment(
	segment: string,
): StaticRouteKey | null {
	return englishRouteBySegment[normalizeSegment(segment)] ?? null;
}

export function normalizePathname(pathname: string): string {
	if (!pathname || pathname === "/") {
		return "/";
	}

	return pathname.endsWith("/") ? pathname.slice(0, -1) : pathname;
}

export function isRouteActive(
	pathname: string,
	route: StaticRouteKey,
	locale: Locale,
): boolean {
	const normalizedPathname = normalizePathname(pathname);
	const routePath = normalizePathname(getLocalizedPathname(route, locale));

	if (route === "news") {
		return (
			normalizedPathname === routePath ||
			normalizedPathname.startsWith(`${routePath}/`)
		);
	}

	return normalizedPathname === routePath;
}

export function getLocaleAlternatesForHome(
	baseUrl: string,
): Record<string, string> {
	const entries = locales.map(
		(locale) => [locale, `${baseUrl}${getLocalizedHomePath(locale)}`] as const,
	);

	return {
		...Object.fromEntries(entries),
		"x-default": `${baseUrl}${getLocalizedHomePath(defaultLocale)}`,
	};
}

export function getLocaleAlternatesForRoute(
	route: StaticRouteKey,
	baseUrl: string,
): Record<string, string> {
	const entries = locales.map(
		(locale) =>
			[locale, `${baseUrl}${getLocalizedPathname(route, locale)}`] as const,
	);

	return {
		...Object.fromEntries(entries),
		"x-default": `${baseUrl}${getLocalizedPathname(route, defaultLocale)}`,
	};
}

export function getLocaleAlternatesForNewsArticle(
	slugsByLocale: Partial<Record<Locale, string>>,
	baseUrl: string,
): Record<string, string> {
	const defaultSlug = slugsByLocale[defaultLocale];

	const entries = locales
		.map((locale) => {
			const slug = slugsByLocale[locale] ?? defaultSlug;
			if (!slug) {
				return null;
			}

			return [
				locale,
				`${baseUrl}${getLocalizedNewsArticlePath(slug, locale)}`,
			] as const;
		})
		.filter((entry): entry is readonly [Locale, string] => entry !== null);

	const defaultUrl = defaultSlug
		? getLocalizedNewsArticlePath(defaultSlug, defaultLocale)
		: getLocalizedHomePath(defaultLocale);

	return {
		...Object.fromEntries(entries),
		"x-default": `${baseUrl}${defaultUrl}`,
	};
}
