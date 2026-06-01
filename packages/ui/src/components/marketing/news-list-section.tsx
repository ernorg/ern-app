import { cn } from "@ui/lib/utils";
import type { ReactNode } from "react";
import { Eyebrow } from "./eyebrow";
import { Heading } from "./heading";
import type { Accent } from "./news-card";
import { SectionIntro } from "./section-intro";
import { Text } from "./text";

interface NewsListItem {
	title: string;
	href: string;
	category?: string;
	categoryTone?: Accent;
	date?: string;
}

interface NewsListSectionProps {
	eyebrow?: string;
	heading?: string;
	headingSize?: "lg" | "2xl";
	items: NewsListItem[];
	className?: string;
	/** Optional content rendered below the list (e.g. a "Load more" button) */
	footer?: ReactNode;
}

/**
 * Per-accent wash tint for the row background that slides in on hover.
 * Using a very low opacity so the tint is legible in both light and dark mode.
 */
const accentWash: Record<Accent, string> = {
	primary: "bg-primary/[0.06]",
	emerald: "bg-accent-emerald/[0.06]",
	blue: "bg-accent-blue/[0.06]",
	graphite: "bg-muted",
	violet: "bg-accent-violet/[0.06]",
	amber: "bg-accent-amber/[0.06]",
	rose: "bg-accent-rose/[0.06]",
};

/** Text colour applied to the title on group-hover, keyed by accent */
const accentHoverText: Record<Accent, string> = {
	primary: "group-hover:text-primary",
	emerald: "group-hover:text-accent-emerald",
	blue: "group-hover:text-accent-blue",
	graphite: "group-hover:text-muted-foreground",
	violet: "group-hover:text-accent-violet",
	amber: "group-hover:text-accent-amber",
	rose: "group-hover:text-accent-rose",
};

function NewsListSection({
	eyebrow,
	heading,
	headingSize,
	items,
	className,
	footer,
}: NewsListSectionProps) {
	if (items.length === 0) return null;

	return (
		<section className={cn("py-24 md:py-32", className)}>
			<div className="container">
				{heading && (
					<SectionIntro
						eyebrow={eyebrow}
						heading={heading}
						headingSize={headingSize}
						className="mb-12 lg:mb-16"
					/>
				)}

				<div className="divide-y divide-input">
					{items.map((item) => {
						const accent = item.categoryTone ?? "primary";
						return (
							<a
								key={item.href}
								href={item.href}
								className="group relative flex items-center justify-between gap-4 overflow-hidden py-5 sm:gap-8"
							>
								{/*
								 * Wash panel — slides in from the left on hover.
								 * Colour is keyed to the item's accent so Security rows
								 * wash emerald, Research rows wash blue, and so on.
								 */}
								<span
									aria-hidden="true"
									className={cn(
										"absolute inset-0 origin-left scale-x-0 transition-transform duration-500 ease-[cubic-bezier(0.16,1,0.3,1)] motion-reduce:hidden group-hover:scale-x-100",
										accentWash[accent],
									)}
								/>

								{/* Title */}
								<Heading
									as="h3"
									size="md"
									weight="regular"
									className={cn(
										"relative min-w-0 flex-1 transition-[color,transform] duration-500 ease-[cubic-bezier(0.16,1,0.3,1)] motion-reduce:transition-none group-hover:translate-x-1",
										accentHoverText[accent],
									)}
								>
									{item.title}
								</Heading>

								{/* Meta — fixed-width slots so category + date form consistent vertical lanes */}
								<div className="relative flex shrink-0 items-center transition-transform duration-300 ease-out motion-reduce:transition-none group-hover:-translate-x-1">
									{item.category && (
										<Eyebrow
											as="span"
											tone={accent}
											className="w-[100px] text-right"
										>
											{item.category}
										</Eyebrow>
									)}
									{item.date && (
										<Text
											size="sm"
											className="hidden w-[110px] pl-4 text-right sm:block"
										>
											{item.date}
										</Text>
									)}
								</div>
							</a>
						);
					})}
				</div>

				{footer && <div className="mt-10 flex justify-center">{footer}</div>}
			</div>
		</section>
	);
}

export { NewsListSection, type NewsListSectionProps, type NewsListItem };
