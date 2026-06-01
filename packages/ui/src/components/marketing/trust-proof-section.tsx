import { ArrowUpRight } from "@phosphor-icons/react";
import { cn } from "@ui/lib/utils";
import type { ReactNode } from "react";
import { Eyebrow } from "./eyebrow";
import { Heading } from "./heading";
import { SectionIntro } from "./section-intro";
import { Text } from "./text";

interface TrustProofItem {
	eyebrow: string;
	title: string;
	description: string;
	href: string;
	ctaLabel: string;
	icon?: ReactNode;
	accent?:
		| "primary"
		| "emerald"
		| "blue"
		| "graphite"
		| "violet"
		| "amber"
		| "rose";
}

interface TrustProofSectionProps {
	eyebrow?: string;
	heading: string;
	headingSize?: "lg" | "2xl";
	description?: string;
	items: TrustProofItem[];
	className?: string;
	variant?: "default" | "warm";
}

const sectionVariants = {
	default: "bg-background text-foreground",
	warm: "warm bg-background text-foreground",
} as const;

const accentText = {
	primary: "text-primary",
	emerald: "text-accent-emerald",
	blue: "text-accent-blue",
	graphite: "text-accent-graphite",
	violet: "text-accent-violet",
	amber: "text-accent-amber",
	rose: "text-accent-rose",
} as const;

function TrustProofSection({
	eyebrow,
	heading,
	headingSize,
	description,
	items,
	className,
	variant = "default",
}: TrustProofSectionProps) {
	return (
		<section
			className={cn("py-14 md:py-32", sectionVariants[variant], className)}
		>
			<div className="container">
				<div className="flex flex-col gap-12 lg:gap-16">
					<SectionIntro
						description={description}
						eyebrow={eyebrow}
						heading={heading}
						headingSize={headingSize}
					/>

					<div className="grid grid-cols-1 gap-5 md:grid-cols-3">
						{items.map((item) => {
							const accent = item.accent ?? "primary";

							return (
								<a
									key={item.title}
									href={item.href}
									className="group flex flex-col gap-4 sm:gap-6 rounded-xl bg-card p-6 sm:p-8"
								>
									{item.icon && (
										<span
											className={cn(
												"ph-icon [&_svg]:size-8",
												accentText[accent],
											)}
										>
											{item.icon}
										</span>
									)}

									<Eyebrow as="p" tone={accent}>
										{item.eyebrow}
									</Eyebrow>

									<Heading as="h3" size="md">
										{item.title}
									</Heading>

									<Text size="sm">{item.description}</Text>

									<span className="mt-auto flex items-center gap-1.5 text-sm text-muted-foreground transition-colors duration-200 group-hover:text-foreground">
										{item.ctaLabel}
										<ArrowUpRight className="size-3.5 transition-transform duration-300 group-hover:translate-x-0.5 group-hover:-translate-y-0.5" />
									</span>
								</a>
							);
						})}
					</div>
				</div>
			</div>
		</section>
	);
}

export { type TrustProofItem, TrustProofSection, type TrustProofSectionProps };
