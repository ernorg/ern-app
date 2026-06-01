import { Eyebrow } from "@ui/components/marketing/eyebrow";
import { Heading } from "@ui/components/marketing/heading";
import type { Accent } from "@ui/components/marketing/news-card";
import Image from "next/image";
import Link from "next/link";
import { getTranslations } from "next-intl/server";
import { resolveMediaUrl } from "@/lib/cms/media";
import type { BlogPost } from "@/lib/cms/types";
import { isBlogCategory, isMedia } from "@/lib/cms/types";
import { formatDate } from "@/lib/format";
import { defaultLocale, getLocalizedPathname, type Locale } from "@/lib/i18n";

interface ArticleHeaderProps {
	post: BlogPost;
	locale?: Locale;
}

export async function ArticleHeader({
	post,
	locale = defaultLocale,
}: ArticleHeaderProps) {
	const t = await getTranslations({ locale });
	const featuredImage = isMedia(post.featuredImage) ? post.featuredImage : null;
	const category = isBlogCategory(post.category) ? post.category : null;
	const categoryTone: Accent = (category?.tone as Accent) ?? "graphite";
	const publishedAt = post.createdAt;
	const newsPath = getLocalizedPathname("news", locale);
	const categoryPath = `${newsPath}?category=${category?.slug ?? ""}`;

	return (
		<header className="mx-auto max-w-3xl">
			<nav
				aria-label={t("navigation_news")}
				className="mb-8 font-mono font-medium text-[11px] uppercase tracking-[0.12em]"
			>
				<ol className="flex items-center gap-2">
					<li>
						<Link
							className="text-muted-foreground transition-colors hover:text-foreground"
							href={newsPath}
						>
							{t("navigation_news")}
						</Link>
					</li>
					{category && (
						<>
							<li aria-hidden="true">
								<span className="text-muted-foreground/50">/</span>
							</li>
							<li>
								<Link
									className="text-muted-foreground transition-colors hover:text-foreground"
									href={categoryPath}
								>
									{category.name}
								</Link>
							</li>
						</>
					)}
				</ol>
			</nav>

			{category && (
				<div className="mb-4">
					<Eyebrow tone={categoryTone}>{category.name}</Eyebrow>
				</div>
			)}

			<Heading as="h1" size="3xl">
				{post.title}
			</Heading>

			<time
				className="mt-6 block text-base text-muted-foreground"
				dateTime={publishedAt}
			>
				{formatDate(publishedAt, locale, "long")}
			</time>

			{featuredImage?.url && (
				<div className="relative mt-10 aspect-[2/1] overflow-hidden rounded-xl md:mt-12">
					<Image
						alt={featuredImage.alt}
						className="object-cover"
						fill
						priority
						sizes="(max-width: 768px) 100vw, 768px"
						src={resolveMediaUrl(featuredImage.url)}
					/>
				</div>
			)}
		</header>
	);
}
