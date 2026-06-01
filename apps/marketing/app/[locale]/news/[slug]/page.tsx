import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { getLocale, getTranslations } from "next-intl/server";
import { ArticleContent } from "@/components/blog/article-content";
import { ArticleHeader } from "@/components/blog/article-header";
import { RelatedArticles } from "@/components/blog/related-articles";
import { siteConfig } from "@/config/site";
import { getBlogPost, getRelatedPosts } from "@/lib/cms/client";
import type { Locale as CmsLocale } from "@/lib/cms/types";
import { isBlogCategory, isMedia, isUser } from "@/lib/cms/types";
import {
	getLanguageTag,
	getLocaleAlternatesForNewsArticle,
	getLocalizedNewsArticlePath,
	getLocalizedPathname,
	getOpenGraphLocale,
	resolveLocale,
} from "@/lib/i18n";
import { getOpenGraphImageUrl } from "@/lib/opengraph";
import {
	createGraph,
	generateBlogPostingSchema,
	generateBreadcrumbs,
	generateWebPage,
	getOrganization,
	getWebSite,
	JsonLd,
} from "@/lib/structured-data";

interface ArticlePageProps {
	params: Promise<{ slug: string }>;
}

async function getBlogPostSafe(slug: string, locale: CmsLocale) {
	try {
		return await getBlogPost(slug, locale);
	} catch (error) {
		console.error("Failed to fetch blog post", { slug, locale, error });
		return null;
	}
}

async function getRelatedPostsSafe(
	categoryId: number,
	excludeId: number,
	locale: CmsLocale,
) {
	try {
		return await getRelatedPosts(categoryId, excludeId, locale);
	} catch (error) {
		console.error("Failed to fetch related blog posts", {
			categoryId,
			excludeId,
			locale,
			error,
		});
		return [];
	}
}

export async function generateMetadata({
	params,
}: ArticlePageProps): Promise<Metadata> {
	const locale = resolveLocale(await getLocale());
	const t = await getTranslations({ locale });
	const { slug } = await params;
	const post = await getBlogPostSafe(slug, locale as CmsLocale);

	if (!post) {
		return {
			title: t("pages_not_found_title"),
		};
	}

	const title = post.meta?.title || post.title;
	const description = post.meta?.description || post.excerpt || "";

	const metaImage = isMedia(post.meta?.image) ? post.meta.image : null;
	const featuredImage = isMedia(post.featuredImage) ? post.featuredImage : null;
	const ogImage = metaImage || featuredImage;
	const localizedPath = getLocalizedNewsArticlePath(slug, locale);

	return {
		title: `${title} - Ern`,
		description,
		alternates: {
			canonical: `${siteConfig.url}${localizedPath}`,
			languages: getLocaleAlternatesForNewsArticle(
				{ en: post.slug },
				siteConfig.url,
			),
		},
		openGraph: {
			title: `${title} - Ern`,
			description,
			locale: getOpenGraphLocale(locale),
			url: `${siteConfig.url}${localizedPath}`,
			type: "article",
			publishedTime: post.createdAt,
			modifiedTime: post.updatedAt,
			images: ogImage?.url
				? [{ url: ogImage.url, alt: ogImage.alt }]
				: {
						url: getOpenGraphImageUrl({
							title,
							description,
						}),
					},
		},
		twitter: {
			title: `${title} - Ern`,
			description,
			card: ogImage?.url ? "summary_large_image" : "summary",
		},
	};
}

export default async function ArticlePage({ params }: ArticlePageProps) {
	const locale = resolveLocale(await getLocale());
	const t = await getTranslations({ locale });
	const { slug } = await params;
	const post = await getBlogPostSafe(slug, locale as CmsLocale);

	if (!post) {
		notFound();
	}

	const category = isBlogCategory(post.category) ? post.category : null;
	const featuredImage = isMedia(post.featuredImage) ? post.featuredImage : null;
	const author = isUser(post.author) ? post.author : null;

	const relatedPosts = category
		? await getRelatedPostsSafe(category.id, post.id, locale as CmsLocale)
		: [];
	const newsPath = getLocalizedPathname("news", locale);
	const articlePath = getLocalizedNewsArticlePath(slug, locale);
	const languageTag = getLanguageTag(locale);

	const structuredData = createGraph(
		getOrganization(),
		getWebSite(),
		generateWebPage(
			articlePath,
			post.meta?.title || post.title,
			post.meta?.description || post.excerpt,
			languageTag,
		),
		generateBreadcrumbs([
			{ title: t("navigation_news"), url: newsPath },
			{ title: post.title, url: articlePath },
		]),
		generateBlogPostingSchema({
			title: post.title,
			description: post.meta?.description || post.excerpt || "",
			slug: post.slug,
			publishedAt: post.createdAt,
			updatedAt: post.updatedAt,
			author: author?.name || undefined,
			image: featuredImage?.url || undefined,
			urlPath: articlePath,
			inLanguage: languageTag,
		}),
	);

	return (
		<main>
			<div className="container pt-12 pb-20 md:pt-16">
				<JsonLd data={structuredData} />

				<ArticleHeader locale={locale} post={post} />

				<div className="mt-12 md:mt-16">
					<ArticleContent content={post.content} />
				</div>
			</div>

			<RelatedArticles locale={locale} posts={relatedPosts} />
		</main>
	);
}
