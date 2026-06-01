import type { Metadata } from "next";
import { getLocale, getTranslations } from "next-intl/server";
import ShareAndEarnContent from "@/components/pages/share-and-earn-content";
import { siteConfig } from "@/config/site";
import {
	getLanguageTag,
	getLocaleAlternatesForRoute,
	getLocalizedPathname,
	getOpenGraphLocale,
	resolveLocale,
} from "@/lib/i18n";
import { getOpenGraphImageUrl } from "@/lib/opengraph";
import {
	createGraph,
	generateBreadcrumbs,
	generateHowTo,
	generateWebPage,
	getOrganization,
	getWebSite,
	JsonLd,
} from "@/lib/structured-data";

export const generateMetadata = async (): Promise<Metadata> => {
	const locale = resolveLocale(await getLocale());
	const t = await getTranslations({ locale });
	const localizedPath = getLocalizedPathname("shareAndEarn", locale);

	return {
		title: t("pages_share_to_earn_title"),
		description: t("pages_share_to_earn_description"),
		alternates: {
			canonical: `${siteConfig.url}${localizedPath}`,
			languages: getLocaleAlternatesForRoute("shareAndEarn", siteConfig.url),
		},
		openGraph: {
			title: t("pages_share_to_earn_title"),
			description: t("pages_share_to_earn_description"),
			url: `${siteConfig.url}${localizedPath}`,
			locale: getOpenGraphLocale(locale),
			images: {
				url: getOpenGraphImageUrl({
					title: t("pages_share_to_earn_hero_headline"),
					description: t("pages_share_to_earn_description"),
				}),
			},
		},
		twitter: {
			title: t("pages_share_to_earn_title"),
			description: t("pages_share_to_earn_description"),
		},
	};
};

export default async function ShareAndEarn() {
	const locale = resolveLocale(await getLocale());
	const t = await getTranslations({ locale });
	const localizedPath = getLocalizedPathname("shareAndEarn", locale);
	const languageTag = getLanguageTag(locale);

	const structuredData = createGraph(
		getOrganization(),
		getWebSite(),
		generateWebPage(
			localizedPath,
			t("pages_share_to_earn_title"),
			t("pages_share_to_earn_description"),
			languageTag,
		),
		generateBreadcrumbs([
			{
				title: t("pages_share_to_earn_hero_headline"),
				url: localizedPath,
			},
		]),
		generateHowTo(
			`${t("pages_share_to_earn_hero_headline")} - ${t("brand_name")}`,
			t("pages_share_to_earn_description"),
			[
				{
					name: t("pages_share_to_earn_how_it_works_share_title"),
					text: t("pages_share_to_earn_how_it_works_share_description"),
				},
				{
					name: t("pages_share_to_earn_how_it_works_earn_title"),
					text: t("pages_share_to_earn_how_it_works_earn_description"),
				},
				{
					name: t("pages_share_to_earn_how_it_works_collect_title"),
					text: t("pages_share_to_earn_how_it_works_collect_description"),
				},
			],
		),
	);

	return (
		<main>
			<JsonLd data={structuredData} />
			<ShareAndEarnContent />
		</main>
	);
}
