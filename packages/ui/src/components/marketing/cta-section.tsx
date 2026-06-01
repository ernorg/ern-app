import { Logo } from "@ui/components/ui/logo";
import { cn } from "@ui/lib/utils";
import type { ReactNode } from "react";
import { Eyebrow } from "./eyebrow";
import { Heading } from "./heading";

interface CtaSectionProps {
	/** Small uppercase label above the heading */
	eyebrow?: string;
	/** Main heading text */
	heading: string;
	/** Action buttons */
	actions?: ReactNode;
	/** Additional className */
	className?: string;
}

function CtaSection({ eyebrow, heading, actions, className }: CtaSectionProps) {
	return (
		<section
			className={cn(
				"relative overflow-hidden pt-20 pb-12 md:pt-[120px] md:pb-16 bg-background",
				className,
			)}
		>
			<div className="container relative z-10">
				<div className="max-w-[800px] space-y-8">
					{eyebrow && <Eyebrow as="p">{eyebrow}</Eyebrow>}
					<Heading as="h2" size="2xl">
						{heading}
					</Heading>
					{actions && (
						<div className="relative z-10 flex flex-wrap gap-2">{actions}</div>
					)}
				</div>

				<Logo
					aria-hidden="true"
					className="absolute right-0 bottom-0 hidden h-56 md:block lg:h-64"
					variant="icon"
				/>
			</div>
		</section>
	);
}

export { CtaSection, type CtaSectionProps };
