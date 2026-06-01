import { cn } from "@ui/lib/utils";
import type { ReactNode } from "react";
import { Eyebrow } from "./eyebrow";
import { Heading } from "./heading";

interface StatsStripItem {
	label: string;
	value: ReactNode;
	/** Accent the value in primary color */
	highlight?: boolean;
}

interface StatsStripSectionProps {
	items: StatsStripItem[];
	className?: string;
}

/**
 * A row of stat cards on a muted background — scannable key metrics.
 * Uses card fills (no borders) to match the homepage design language.
 */
function StatsStripSection({ items, className }: StatsStripSectionProps) {
	return (
		<section className={cn("bg-background py-6 md:py-8", className)}>
			<div className="container">
				<div
					className={cn(
						"grid grid-cols-2 gap-4",
						items.length === 3 && "md:grid-cols-3",
						items.length === 4 && "md:grid-cols-4",
						items.length >= 5 && "md:grid-cols-5",
					)}
				>
					{items.map((item) => (
						<div
							key={item.label}
							className="flex flex-col gap-2 rounded-xl bg-card p-6 md:p-8"
						>
							<Eyebrow as="p" size="sm">
								{item.label}
							</Eyebrow>
							<Heading
								as="p"
								size="md"
								weight="regular"
								tone={item.highlight ? "primary" : "default"}
							>
								{item.value}
							</Heading>
						</div>
					))}
				</div>
			</div>
		</section>
	);
}

export { StatsStripSection, type StatsStripSectionProps, type StatsStripItem };
