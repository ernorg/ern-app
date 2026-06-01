/**
 * Locale registry: single source of truth for supported locales and metadata.
 */
export const LOCALE_REGISTRY = [
	{
		code: "en",
		label: "English",
		englishName: "English",
		languageTag: "en-US",
		openGraphTag: "en_US",
		isRtl: false,
	},
	{
		code: "es",
		label: "Español",
		englishName: "Spanish",
		languageTag: "es-ES",
		openGraphTag: "es_ES",
		isRtl: false,
	},
	{
		code: "pt-pt",
		label: "Português (Portugal)",
		englishName: "Portuguese (Portugal)",
		languageTag: "pt-PT",
		openGraphTag: "pt_PT",
		isRtl: false,
	},
	{
		code: "pt-br",
		label: "Português (Brasil)",
		englishName: "Portuguese (Brazil)",
		languageTag: "pt-BR",
		openGraphTag: "pt_BR",
		isRtl: false,
	},
	{
		code: "fr",
		label: "Français",
		englishName: "French",
		languageTag: "fr-FR",
		openGraphTag: "fr_FR",
		isRtl: false,
	},
	{
		code: "de",
		label: "Deutsch",
		englishName: "German",
		languageTag: "de-DE",
		openGraphTag: "de_DE",
		isRtl: false,
	},
	{
		code: "it",
		label: "Italiano",
		englishName: "Italian",
		languageTag: "it-IT",
		openGraphTag: "it_IT",
		isRtl: false,
	},
	{
		code: "ja",
		label: "日本語",
		englishName: "Japanese",
		languageTag: "ja-JP",
		openGraphTag: "ja_JP",
		isRtl: false,
	},
	{
		code: "ko",
		label: "한국어",
		englishName: "Korean",
		languageTag: "ko-KR",
		openGraphTag: "ko_KR",
		isRtl: false,
	},
	{
		code: "zh",
		label: "中文",
		englishName: "Chinese",
		languageTag: "zh-CN",
		openGraphTag: "zh_CN",
		isRtl: false,
	},
	{
		code: "pl",
		label: "Polski",
		englishName: "Polish",
		languageTag: "pl-PL",
		openGraphTag: "pl_PL",
		isRtl: false,
	},
	{
		code: "tr",
		label: "Türkçe",
		englishName: "Turkish",
		languageTag: "tr-TR",
		openGraphTag: "tr_TR",
		isRtl: false,
	},
	{
		code: "ar",
		label: "العربية",
		englishName: "Arabic",
		languageTag: "ar-SA",
		openGraphTag: "ar_SA",
		isRtl: true,
	},
] as const;

export type SupportedLocale = (typeof LOCALE_REGISTRY)[number]["code"];

export const SUPPORTED_LOCALES = LOCALE_REGISTRY.map(
	(locale) => locale.code,
) as unknown as readonly [SupportedLocale, ...SupportedLocale[]];

export const DEFAULT_LOCALE: SupportedLocale = "en";

function createLocaleRecord<T>(
	mapper: (locale: (typeof LOCALE_REGISTRY)[number]) => T,
): Record<SupportedLocale, T> {
	return Object.fromEntries(
		LOCALE_REGISTRY.map((locale) => [locale.code, mapper(locale)]),
	) as Record<SupportedLocale, T>;
}

/** Native locale names for UI display */
export const LOCALE_NAMES = createLocaleRecord((locale) => locale.label);

/** English locale names for AI prompts and logging */
export const LOCALE_ENGLISH_NAMES = createLocaleRecord(
	(locale) => locale.englishName,
);

/** BCP-47 language tags by locale */
export const LOCALE_LANGUAGE_TAGS = createLocaleRecord(
	(locale) => locale.languageTag,
);

/** OpenGraph locale tags by locale */
export const LOCALE_OPEN_GRAPH_TAGS = createLocaleRecord(
	(locale) => locale.openGraphTag,
);

/** Locale labels for CMS Payload localization config */
export const CMS_LOCALE_OPTIONS = LOCALE_REGISTRY.map((locale) => ({
	code: locale.code,
	label: locale.label,
})) as ReadonlyArray<{ code: SupportedLocale; label: string }>;

/** Right-to-left locale codes */
export const RTL_LOCALES = new Set(
	LOCALE_REGISTRY.filter((locale) => locale.isRtl).map((locale) => locale.code),
) as ReadonlySet<SupportedLocale>;

export function isRtlLocale(locale: SupportedLocale): boolean {
	return RTL_LOCALES.has(locale);
}
