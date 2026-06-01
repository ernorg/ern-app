"use client";

import type { NewsListItem } from "@ui/components/marketing/news-list-section";
import { NewsListSection } from "@ui/components/marketing/news-list-section";
import { Button } from "@ui/components/ui/button";
import { useState } from "react";

export { NewsCard } from "@ui/components/marketing/news-card";

const ARTICLES_PER_BATCH = 10;

interface ArticleListProps {
	items: NewsListItem[];
	loadMoreLabel: string;
}

export function ArticleList({ items, loadMoreLabel }: ArticleListProps) {
	const [visibleCount, setVisibleCount] = useState(ARTICLES_PER_BATCH);
	const visibleItems = items.slice(0, visibleCount);
	const hasMore = visibleCount < items.length;

	return (
		<NewsListSection
			items={visibleItems}
			className="py-8 md:py-12"
			footer={
				hasMore ? (
					<Button
						colorScheme="secondary"
						variant="soft"
						size="lg"
						onClick={() =>
							setVisibleCount((prev) =>
								Math.min(prev + ARTICLES_PER_BATCH, items.length),
							)
						}
					>
						{loadMoreLabel}
					</Button>
				) : undefined
			}
		/>
	);
}
