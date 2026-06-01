import type { Accent } from "@ui/components/marketing/news-card";
import type { BlogPost } from "./types";
import { isBlogCategory } from "./types";

interface NewsPostData {
	title: string;
	excerpt?: string;
	href: string;
	category?: string;
	categoryTone?: Accent;
	ctaLabel?: string;
	date?: string;
}

interface NewsListItemData {
	title: string;
	href: string;
	category?: string;
	categoryTone?: Accent;
	date?: string;
}

/** Extract category info once to avoid calling isBlogCategory twice per post. */
function resolveCategory(post: BlogPost) {
	const cat = isBlogCategory(post.category) ? post.category : null;
	return {
		name: cat?.name,
		tone: (cat?.tone as Accent) ?? "primary",
	};
}

export function toFeaturedPost(
	post: BlogPost,
	href: string,
	opts: { dateFormatter: (d: string) => string; ctaLabel?: string },
): NewsPostData {
	const { name, tone } = resolveCategory(post);
	return {
		title: post.title,
		excerpt: post.excerpt ?? undefined,
		href,
		category: name,
		categoryTone: tone,
		ctaLabel: opts.ctaLabel,
		date: opts.dateFormatter(post.createdAt),
	};
}

export function toNewsPost(
	post: BlogPost,
	href: string,
	opts?: { ctaLabel?: string },
): NewsPostData {
	const { name, tone } = resolveCategory(post);
	return {
		title: post.title,
		excerpt: post.excerpt ?? undefined,
		href,
		category: name,
		categoryTone: tone,
		ctaLabel: opts?.ctaLabel,
	};
}

export function toNewsListItem(
	post: BlogPost,
	href: string,
	opts: { dateFormatter: (d: string) => string },
): NewsListItemData {
	const { name, tone } = resolveCategory(post);
	return {
		title: post.title,
		href,
		category: name,
		categoryTone: tone,
		date: opts.dateFormatter(post.createdAt),
	};
}
