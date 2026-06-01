import { cn } from "@ui/lib/utils";
import type { ReactNode } from "react";
import { Eyebrow } from "./eyebrow";
import { Heading } from "./heading";

interface SplitContentSectionProps {
	/** Large heading displayed on the left column */
	heading: ReactNode;
	/** Body content displayed on the right column */
	children: ReactNode;
	/** Optional eyebrow label above the heading */
	eyebrow?: string;
	/** Additional className for layout positioning */
	className?: string;
}

function SplitContentSection({
	heading,
	children,
	eyebrow,
	className,
}: SplitContentSectionProps) {
	return (
		<section className={cn("bg-card py-20 md:py-28", className)}>
			<div className="container">
				<div className="grid grid-cols-1 gap-10 md:grid-cols-2 md:gap-16 lg:gap-24">
					{/* Left column — heading with accent divider */}
					<div className="flex flex-col gap-5">
						{eyebrow && <Eyebrow as="p">{eyebrow}</Eyebrow>}
						<div className="h-0.5 w-20 bg-primary" />
						<Heading as="h2" size="xl">
							{heading}
						</Heading>
					</div>

					{/* Right column — body content */}
					<div className="flex flex-col gap-6">{children}</div>
				</div>
			</div>
		</section>
	);
}

export { SplitContentSection, type SplitContentSectionProps };
