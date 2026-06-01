import { cn } from "@ui/lib/utils";
import type { ReactNode } from "react";
import { Eyebrow } from "./eyebrow";
import { Heading } from "./heading";
import { Text } from "./text";

interface PageHeroSectionProps {
	/** Small uppercase label above the heading */
	eyebrow?: string;
	/** Main heading — typically the page mission or title */
	heading: ReactNode;
	/** Optional description below the heading */
	description?: string;
	/** Action buttons below the description */
	actions?: ReactNode;
	/** Hero image element — rendered as a full-width banner below the heading */
	image?: ReactNode;
	/** Secondary content block below the image (e.g. philosophy split) */
	children?: ReactNode;
	/** Additional className for layout positioning */
	className?: string;
}

function PageHeroSection({
	eyebrow,
	heading,
	description,
	actions,
	image,
	children,
	className,
}: PageHeroSectionProps) {
	return (
		<section
			className={cn("bg-background pt-12 pb-20 md:pt-16 md:pb-28", className)}
		>
			<div className="container">
				<div className="flex flex-col gap-6">
					{eyebrow && <Eyebrow as="p">{eyebrow}</Eyebrow>}
					<div className="max-w-[700px]">
						<Heading as="h1" size="3xl">
							{heading}
						</Heading>
					</div>
					{description && (
						<div className="max-w-2xl">
							<Text size="lg">{description}</Text>
						</div>
					)}
					{actions && (
						<div className="flex flex-wrap items-center gap-3 pt-2">
							{actions}
						</div>
					)}
				</div>

				{/* Full-width hero image */}
				{image && (
					<div className="mt-12 overflow-hidden rounded-sm md:mt-16">
						{image}
					</div>
				)}

				{/* Optional content below image — same section, no bg change */}
				{children && <div className="mt-16 md:mt-24">{children}</div>}
			</div>
		</section>
	);
}

export { PageHeroSection, type PageHeroSectionProps };
