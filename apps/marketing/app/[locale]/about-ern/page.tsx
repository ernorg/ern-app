import type { Metadata } from "next";
import { getLocale, getTranslations } from "next-intl/server";
import AboutContent from "@/components/pages/about-content";
import { siteConfig } from "@/config/site";
import { getPageBySlug } from "@/lib/cms/client";
import type { TeamMember } from "@/lib/cms/types";
import { isTeamBlock, isTeamMember } from "@/lib/cms/types";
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
	generateWebPage,
	getOrganization,
	getWebSite,
	JsonLd,
} from "@/lib/structured-data";

export const generateMetadata = async (): Promise<Metadata> => {
	const locale = resolveLocale(await getLocale());
	const t = await getTranslations({ locale });
	const localizedPath = getLocalizedPathname("about", locale);

	return {
		title: t("pages_about_title"),
		description: t("pages_about_description"),
		alternates: {
			canonical: `${siteConfig.url}${localizedPath}`,
			languages: getLocaleAlternatesForRoute("about", siteConfig.url),
		},
		openGraph: {
			title: t("pages_about_title"),
			description: t("pages_about_description"),
			url: `${siteConfig.url}${localizedPath}`,
			locale: getOpenGraphLocale(locale),
			images: {
				url: getOpenGraphImageUrl({
					title: t("pages_about_title"),
					description: t("pages_about_description"),
				}),
			},
		},
		twitter: {
			title: t("pages_about_title"),
			description: t("pages_about_description"),
		},
	};
};

export default async function AboutErn() {
	const locale = resolveLocale(await getLocale());
	const t = await getTranslations({ locale });
	const localizedPath = getLocalizedPathname("about", locale);
	const languageTag = getLanguageTag(locale);

	// Fetch about page from CMS for team members
	let teamMembers: TeamMember[] = [];
	try {
		const page = await getPageBySlug("about-ern", locale);
		const teamBlock = page?.layout?.find(isTeamBlock);
		teamMembers = teamBlock?.members?.filter(isTeamMember) ?? [];
	} catch (error) {
		// CMS unavailable — render page without team section
		console.warn("[AboutErn] Failed to fetch team data from CMS:", error);
	}

	const structuredData = createGraph(
		getOrganization(),
		getWebSite(),
		generateWebPage(
			localizedPath,
			t("pages_about_title"),
			t("pages_about_description"),
			languageTag,
		),
		generateBreadcrumbs([
			{ title: t("pages_about_title"), url: localizedPath },
		]),
	);

	return (
		<main>
			<JsonLd data={structuredData} id="about-ern-json-ld" />
			<AboutContent teamMembers={teamMembers} />
		</main>
	);
}
