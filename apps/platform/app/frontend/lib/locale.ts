const DEFAULT_LOCALE = "en";

export function localizedPath(path: string, locale: string) {
	const normalizedPath = path === "" ? "/" : path;
	if (locale === DEFAULT_LOCALE) return normalizedPath;
	return normalizedPath === "/" ? `/${locale}` : `/${locale}${normalizedPath}`;
}
