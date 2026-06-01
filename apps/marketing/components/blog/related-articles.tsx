import { Eyebrow } from "@ui/components/marketing/eyebrow";
import { Heading } from "@ui/components/marketing/heading";
import { NewsCard } from "@ui/components/marketing/news-card";
import { getTranslations } from "next-intl/server";
import { toNewsPost } from "@/lib/cms/mappers";
import type { BlogPost } from "@/lib/cms/types";
import {
	defaultLocale,
	getLocalizedNewsArticlePath,
	type Locale,
} from "@/lib/i18n";

interface RelatedArticlesProps {
	posts: BlogPost[];
	locale?: Locale;
}

export async function RelatedArticles({
	posts,
	locale = defaultLocale,
}: RelatedArticlesProps) {
	if (posts.length === 0) {
		return null;
	}

	const t = await getTranslations({ locale });

	return (
		<section className="py-20 md:py-28">
			<div className="container">
				<Eyebrow as="p" className="mb-4">
					{t("pages_news_related_eyebrow")}
				</Eyebrow>
				<Heading as="h2" size="2xl">
					{t("pages_news_related_heading")}
				</Heading>

				<div className="mt-12 grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-3">
					{posts.slice(0, 3).map((post) => {
						const href = getLocalizedNewsArticlePath(post.slug, locale);
						return (
							<NewsCard
								key={post.id}
								post={toNewsPost(post, href, {
									ctaLabel: t("pages_news_read_article"),
								})}
							/>
						);
					})}
				</div>
			</div>
		</section>
	);
}
