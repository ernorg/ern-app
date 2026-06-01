import Image from "next/image";
import Link from "next/link";
import { resolveMediaUrl } from "@/lib/cms/media";
import type { BlogPost } from "@/lib/cms/types";
import { isBlogCategory, isMedia } from "@/lib/cms/types";
import {
	defaultLocale,
	getLocalizedNewsArticlePath,
	type Locale,
} from "@/lib/i18n";
import { cn } from "@/lib/utils";

interface ArticleCardProps {
	post: BlogPost;
	variant?: "default" | "featured" | "compact";
	locale?: Locale;
}

function formatDate(dateString: string, locale: Locale): string {
	const date = new Date(dateString);
	return new Intl.DateTimeFormat(locale, {
		year: "numeric",
		month: "long",
		day: "numeric",
	}).format(date);
}

export function ArticleCard({
	post,
	variant = "default",
	locale = defaultLocale,
}: ArticleCardProps) {
	const featuredImage = isMedia(post.featuredImage) ? post.featuredImage : null;
	const category = isBlogCategory(post.category) ? post.category : null;
	const publishedAt = post.createdAt;
	const postPath = getLocalizedNewsArticlePath(post.slug, locale);

	if (variant === "compact") {
		return (
			<Link
				className="group flex flex-col gap-1.5 py-5 transition-colors hover:bg-card-hover hover:shadow-card-hover"
				href={postPath}
			>
				<h3 className="font-display font-medium text-foreground text-lg leading-snug tracking-tight transition-colors group-hover:text-primary md:text-xl">
					{post.title}
				</h3>
				<div className="flex items-center gap-3">
					{category && (
						<span className="font-medium text-primary text-xs uppercase tracking-wider">
							{category.name}
						</span>
					)}
					<time
						className="text-muted-foreground text-xs tabular-nums"
						dateTime={publishedAt}
					>
						{formatDate(publishedAt, locale)}
					</time>
				</div>
			</Link>
		);
	}

	return (
		<Link
			className={cn(
				"group block",
				"rounded-lg focus:outline-none focus-visible:ring-2 focus-visible:ring-primary focus-visible:ring-offset-2 focus-visible:ring-offset-background",
			)}
			href={postPath}
		>
			<article
				className={cn(
					"flex h-full flex-col",
					variant === "featured" && "gap-5",
					variant === "default" && "gap-4",
				)}
			>
				{featuredImage?.url && (
					<div
						className={cn(
							"relative overflow-hidden rounded-lg bg-muted",
							variant === "featured" && "aspect-[16/10]",
							variant === "default" && "aspect-[16/10]",
						)}
					>
						<Image
							alt={featuredImage.alt}
							className="object-cover transition-transform duration-500 ease-out group-hover:scale-[1.02]"
							fill
							sizes={
								variant === "featured"
									? "(max-width: 768px) 100vw, 50vw"
									: "(max-width: 768px) 100vw, (max-width: 1024px) 50vw, 33vw"
							}
							src={resolveMediaUrl(featuredImage.url)}
						/>
					</div>
				)}

				<div className="flex flex-col gap-2">
					<div className="flex items-center gap-3">
						{category && (
							<span className="font-medium text-primary text-xs uppercase tracking-wider">
								{category.name}
							</span>
						)}
						<time
							className="text-muted-foreground text-xs"
							dateTime={publishedAt}
						>
							{formatDate(publishedAt, locale)}
						</time>
					</div>

					<h3
						className={cn(
							"font-display font-medium text-foreground leading-snug tracking-tight transition-colors group-hover:text-primary",
							variant === "featured" && "line-clamp-3 text-2xl md:text-3xl",
							variant === "default" && "line-clamp-2 text-lg",
						)}
					>
						{post.title}
					</h3>

					{post.excerpt && variant === "featured" && (
						<p className="mt-1 line-clamp-2 text-base text-muted-foreground leading-relaxed">
							{post.excerpt}
						</p>
					)}
				</div>
			</article>
		</Link>
	);
}
