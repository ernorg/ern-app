import { cn } from "@ui/lib/utils";
import { NewsCard, type NewsPost } from "./news-card";

interface FeaturedPostSectionProps {
	post: NewsPost;
	className?: string;
}

/**
 * Full-width section wrapper around NewsCard variant="featured".
 * Use when the featured article stands alone as a page section.
 */
function FeaturedPostSection({ post, className }: FeaturedPostSectionProps) {
	return (
		<section className={cn("py-24 md:py-32", className)}>
			<div className="container">
				<NewsCard post={post} variant="featured" />
			</div>
		</section>
	);
}

export {
	FeaturedPostSection,
	type FeaturedPostSectionProps,
	/** @deprecated Use `NewsPost` from `news-card` instead. */
	type NewsPost as FeaturedPost,
};
