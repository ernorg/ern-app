import type { MetadataRoute } from "next";
import { siteConfig } from "@/config/site";
import { getBlogPosts } from "@/lib/cms/client";
import {
	defaultLocale,
	getLocalizedHomePath,
	getLocalizedNewsArticlePath,
	getLocalizedPathname,
	locales,
} from "@/lib/i18n";

export default async function sitemap(): Promise<MetadataRoute.Sitemap> {
	const baseUrl = siteConfig.url;
	const now = new Date();
	const staticRoutes = [
		{
			route: "about",
			changeFrequency: "weekly" as const,
			priority: 0.8,
		},
		{
			route: "shareAndEarn",
			changeFrequency: "weekly" as const,
			priority: 0.7,
		},
		{
			route: "news",
			changeFrequency: "daily" as const,
			priority: 0.8,
		},
		{
			route: "terms",
			changeFrequency: "monthly" as const,
			priority: 0.3,
		},
		{
			route: "privacyPolicy",
			changeFrequency: "monthly" as const,
			priority: 0.3,
		},
	] as const;

	const homeEntries: MetadataRoute.Sitemap = locales.map((locale) => ({
		url: `${baseUrl}${getLocalizedHomePath(locale)}`,
		lastModified: now,
		changeFrequency: "daily",
		priority: locale === defaultLocale ? 1 : 0.9,
		alternates: {
			languages: Object.fromEntries(
				locales.map((language) => [
					language,
					`${baseUrl}${getLocalizedHomePath(language)}`,
				]),
			),
		},
	}));

	const staticEntries: MetadataRoute.Sitemap = staticRoutes.flatMap(
		(routeConfig) =>
			locales.map((locale) => ({
				url: `${baseUrl}${getLocalizedPathname(routeConfig.route, locale)}`,
				lastModified: now,
				changeFrequency: routeConfig.changeFrequency,
				priority: routeConfig.priority,
				alternates: {
					languages: Object.fromEntries(
						locales.map((language) => [
							language,
							`${baseUrl}${getLocalizedPathname(routeConfig.route, language)}`,
						]),
					),
				},
			})),
	);

	const baseEntries: MetadataRoute.Sitemap = [...homeEntries, ...staticEntries];

	try {
		const newsEntries: MetadataRoute.Sitemap = [];
		let page = 1;

		while (true) {
			const response = await getBlogPosts({ page, limit: 100 });

			if (!response.docs.length) {
				break;
			}

			for (const post of response.docs) {
				for (const locale of locales) {
					newsEntries.push({
						url: `${baseUrl}${getLocalizedNewsArticlePath(post.slug, locale)}`,
						lastModified: new Date(post.updatedAt),
						changeFrequency: "weekly",
						priority: 0.7,
						alternates: {
							languages: Object.fromEntries(
								locales.map((language) => [
									language,
									`${baseUrl}${getLocalizedNewsArticlePath(post.slug, language)}`,
								]),
							),
						},
					});
				}
			}

			if (!response.hasNextPage) {
				break;
			}

			page += 1;
		}

		return [...baseEntries, ...newsEntries];
	} catch {
		return baseEntries;
	}
}
