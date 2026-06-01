import { PageHeroSection } from "@ui/components/marketing/page-hero-section";
import { Text } from "@ui/components/marketing/text";
import type { Metadata } from "next";
import Image from "next/image";
import { getLocale, getTranslations } from "next-intl/server";
import { siteConfig } from "@/config/site";
import { getBlogPosts } from "@/lib/cms/client";
import { toFeaturedPost, toNewsListItem, toNewsPost } from "@/lib/cms/mappers";
import { resolveMediaUrl } from "@/lib/cms/media";
import type { Locale as CmsLocale } from "@/lib/cms/types";
import { isMedia } from "@/lib/cms/types";
import { formatDate } from "@/lib/format";
import {
	getLanguageTag,
	getLocaleAlternatesForRoute,
	getLocalizedNewsArticlePath,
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
import { ArticleList, NewsCard } from "./news-components";

const FEATURED_COUNT = 1;
const RECENT_COUNT = 3;
const ARCHIVE_PER_PAGE = 10;

export const generateMetadata = async (): Promise<Metadata> => {
	const locale = resolveLocale(await getLocale());
	const t = await getTranslations({ locale });
	const localizedPath = getLocalizedPathname("news", locale);
	const pageTitle = t("navigation_news");
	const socialTitle = `${t("navigation_news")} - ${t("brand_name")}`;
	const newsDescription = t("pages_news_hero_description");

	return {
		title: pageTitle,
		description: newsDescription,
		alternates: {
			canonical: `${siteConfig.url}${localizedPath}`,
			languages: getLocaleAlternatesForRoute("news", siteConfig.url),
		},
		openGraph: {
			title: socialTitle,
			description: newsDescription,
			locale: getOpenGraphLocale(locale),
			url: `${siteConfig.url}${localizedPath}`,
			images: {
				url: getOpenGraphImageUrl({
					title: t("navigation_news"),
					description: newsDescription,
				}),
			},
		},
		twitter: {
			title: socialTitle,
			description: newsDescription,
		},
	};
};

interface NewsPageProps {
	searchParams: Promise<{ page?: string; category?: string }>;
}

export default async function NewsPage({ searchParams }: NewsPageProps) {
	const locale = resolveLocale(await getLocale());
	const t = await getTranslations({ locale });
	const { page: pageParam, category: categorySlug } = await searchParams;
	const page = Number(pageParam) || 1;
	const newsPath = getLocalizedPathname("news", locale);
	const languageTag = getLanguageTag(locale);

	const isFirstPage = page === 1 && !categorySlug;
	const limit = isFirstPage
		? FEATURED_COUNT + RECENT_COUNT + ARCHIVE_PER_PAGE
		: ARCHIVE_PER_PAGE;

	const posts = await getBlogPosts({
		locale: locale as CmsLocale,
		limit,
		page,
		categorySlug,
	});

	const dateFormatter = (d: string) => formatDate(d, languageTag, "short");

	// On page 1 without category filter: first post = featured, next 3 = recent cards, rest = archive
	// On page 2+ or with category filter: all posts go to archive list
	const featuredPost = isFirstPage ? posts.docs[0] : undefined;
	const recentPosts = isFirstPage ? posts.docs.slice(1, 1 + RECENT_COUNT) : [];
	const archivePosts = isFirstPage
		? posts.docs.slice(1 + RECENT_COUNT)
		: posts.docs;

	const structuredData = createGraph(
		getOrganization(),
		getWebSite(),
		generateWebPage(
			newsPath,
			`${t("navigation_news")} - ${t("brand_name")}`,
			t("pages_news_hero_description"),
			languageTag,
		),
		generateBreadcrumbs([{ title: t("navigation_news"), url: newsPath }]),
	);

	// Build featured post image from CMS media
	const featuredImage =
		featuredPost && isMedia(featuredPost.featuredImage)
			? featuredPost.featuredImage
			: null;

	return (
		<main>
			<JsonLd data={structuredData} />

			<PageHeroSection
				eyebrow={t("pages_news_hero_eyebrow")}
				heading={t("pages_news_hero_heading")}
				description={t("pages_news_hero_description")}
				className="pb-8 md:pb-12"
			/>

			{/* Featured + Recent grid — first page only */}
			{isFirstPage && posts.docs.length > 0 && (
				<section className="py-8 md:py-12">
					<div className="container">
						<div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
							{featuredPost && (
								<NewsCard
									post={{
										...toFeaturedPost(
											featuredPost,
											getLocalizedNewsArticlePath(
												featuredPost.slug,
												locale as CmsLocale,
											),
											{
												dateFormatter,
												ctaLabel: t("pages_news_read_article"),
											},
										),
										image: (
											<Image
												src={
													featuredImage?.url
														? resolveMediaUrl(featuredImage.url)
														: "/images/hero-background.png"
												}
												alt={featuredImage?.alt ?? ""}
												fill
												className="object-cover"
												sizes="(max-width: 768px) 100vw, 40vw"
											/>
										),
									}}
									variant="featured"
									className="sm:col-span-3 sm:h-[475px]"
								/>
							)}

							{recentPosts.map((post) => (
								<NewsCard
									key={post.id}
									post={toNewsPost(
										post,
										getLocalizedNewsArticlePath(post.slug, locale as CmsLocale),
									)}
									className="sm:h-[475px]"
								/>
							))}
						</div>
					</div>
				</section>
			)}

			{/* Article list with client-side load more */}
			{archivePosts.length > 0 && (
				<ArticleList
					items={archivePosts.map((post) =>
						toNewsListItem(
							post,
							getLocalizedNewsArticlePath(post.slug, locale as CmsLocale),
							{ dateFormatter },
						),
					)}
					loadMoreLabel={t("pages_news_load_more")}
				/>
			)}

			{posts.docs.length === 0 && (
				<div className="flex flex-col items-center justify-center py-16 text-center">
					<Text>{t("pages_news_empty")}</Text>
				</div>
			)}
		</main>
	);
}
