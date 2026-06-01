import { cn } from "@ui/lib/utils";
import type { ReactNode } from "react";
import { Eyebrow } from "./eyebrow";
import { Heading } from "./heading";
import { Highlight } from "./highlight";
import { Text } from "./text";

/* ------------------------------------------------------------------ */
/*  Types                                                              */
/* ------------------------------------------------------------------ */

interface ShareAndEarnStep {
	title: string;
	description: string;
	icon?: ReactNode;
	accent?: boolean;
}

interface ShareAndEarnHeroSectionProps {
	eyebrow?: string;
	headingPrefix: string;
	headingHighlight: string;
	subtext?: string;
	/** CTA buttons below the description */
	actions?: ReactNode;
	/** Right-side card (the calculator) */
	card?: ReactNode;
	steps?: ShareAndEarnStep[];
	className?: string;
}

/* ------------------------------------------------------------------ */
/*  Component                                                          */
/* ------------------------------------------------------------------ */

function ShareAndEarnHeroSection({
	eyebrow,
	headingPrefix,
	headingHighlight,
	subtext,
	actions,
	card,
	steps,
	className,
}: ShareAndEarnHeroSectionProps) {
	return (
		<section
			className={cn("bg-background pt-12 pb-16 md:pt-16 md:pb-24", className)}
		>
			<div className="container">
				{/* Hero with card */}
				<div className="grid grid-cols-1 gap-10 lg:grid-cols-[1fr_auto] lg:items-start lg:gap-16">
					{/* Left — text content */}
					<div className="flex flex-col gap-8 lg:pt-4">
						{eyebrow && <Eyebrow as="p">{eyebrow}</Eyebrow>}
						<Heading as="h1" size="3xl">
							{headingPrefix} <Highlight>{headingHighlight}</Highlight>
						</Heading>
						{subtext && <Text size="lg">{subtext}</Text>}
						{actions && (
							<div className="flex flex-wrap items-center gap-3 pt-4">
								{actions}
							</div>
						)}
					</div>

					{/* Right — calculator card */}
					{card && <div className="w-full lg:w-[420px]">{card}</div>}
				</div>

				{/* Steps */}
				{steps && steps.length > 0 && (
					<div className="grid grid-cols-1 gap-4 pt-16 md:grid-cols-3">
						{steps.map((step, i) => (
							<div
								key={step.title}
								className={cn(
									"flex flex-col justify-between gap-8 rounded-xl p-8 md:min-h-[180px]",
									step.accent ? "bg-primary/10" : "bg-card",
								)}
							>
								<div className="flex items-start justify-between">
									<span
										className={cn(
											"font-mono text-2xl tabular-nums",
											step.accent
												? "text-primary/60"
												: "text-muted-foreground/40",
										)}
									>
										{String(i + 1).padStart(2, "0")}
									</span>
									{step.icon}
								</div>
								<div className="flex flex-col gap-2">
									<Heading as="h3" size="base">
										{step.title}
									</Heading>
									<Text size="sm" tone={step.accent ? "subdued" : "default"}>
										{step.description}
									</Text>
								</div>
							</div>
						))}
					</div>
				)}
			</div>
		</section>
	);
}

export {
	ShareAndEarnHeroSection,
	type ShareAndEarnHeroSectionProps,
	type ShareAndEarnStep,
};
