import type { Metadata } from "next";
import { getLocale, getTranslations } from "next-intl/server";
import { ArticleContent } from "@/components/blog/article-content";
import { LegalPageLayout } from "@/components/shared/legal-page";
import { siteConfig } from "@/config/site";
import { getLegalDocByType } from "@/lib/cms/client";
import type { Locale as CmsLocale } from "@/lib/cms/types";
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

async function getTermsContent(locale: CmsLocale) {
	return getLegalDocByType("terms", locale);
}

export const generateMetadata = async (): Promise<Metadata> => {
	const locale = resolveLocale(await getLocale());
	const t = await getTranslations({ locale });
	const localizedPath = getLocalizedPathname("terms", locale);
	const legalDoc = await getTermsContent(locale as CmsLocale);

	const title =
		legalDoc?.meta?.title || legalDoc?.title || t("pages_terms_title");
	const description =
		legalDoc?.meta?.description ||
		legalDoc?.summary ||
		t("pages_terms_description");

	return {
		title,
		description,
		alternates: {
			canonical: `${siteConfig.url}${localizedPath}`,
			languages: getLocaleAlternatesForRoute("terms", siteConfig.url),
		},
		openGraph: {
			title,
			description,
			url: `${siteConfig.url}${localizedPath}`,
			locale: getOpenGraphLocale(locale),
			images: {
				url: getOpenGraphImageUrl({
					title,
					description,
				}),
			},
		},
		twitter: {
			title,
			description,
		},
	};
};

export default async function Terms() {
	const locale = resolveLocale(await getLocale());
	const t = await getTranslations({ locale });
	const localizedPath = getLocalizedPathname("terms", locale);
	const languageTag = getLanguageTag(locale);
	const legalDoc = await getTermsContent(locale as CmsLocale);

	const title =
		legalDoc?.title || legalDoc?.meta?.title || t("pages_terms_title");
	const subtitle = legalDoc?.summary || t("pages_terms_description");
	const description =
		legalDoc?.meta?.description ||
		legalDoc?.summary ||
		t("pages_terms_description");

	const lastUpdatedDate = legalDoc?.effectiveDate || legalDoc?.updatedAt;
	const formattedDate = lastUpdatedDate
		? new Intl.DateTimeFormat(languageTag, { dateStyle: "long" }).format(
				new Date(lastUpdatedDate),
			)
		: null;
	const lastUpdated = formattedDate
		? t("pages_legal_last_updated", { date: formattedDate })
		: t("pages_legal_last_updated_unknown");

	const structuredData = createGraph(
		getOrganization(),
		getWebSite(),
		generateWebPage(localizedPath, title, description, languageTag),
		generateBreadcrumbs([{ title, url: localizedPath }]),
	);

	return (
		<LegalPageLayout
			title={title}
			subtitle={subtitle}
			lastUpdated={lastUpdated}
		>
			<JsonLd data={structuredData} />
			{legalDoc?.content ? (
				<ArticleContent content={legalDoc.content} className="max-w-none" />
			) : (
				<p className="font-sans text-base leading-relaxed text-black/70">
					{t("pages_legal_content_unavailable")}
				</p>
			)}
		</LegalPageLayout>
	);
}
