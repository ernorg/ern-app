import { Info } from "@phosphor-icons/react";
import {
	Tooltip,
	TooltipPopup,
	TooltipProvider,
	TooltipTrigger,
} from "@ui/components/ui/tooltip";
import { cn } from "@ui/lib/utils";
import type { ReactNode } from "react";
import { Eyebrow } from "./eyebrow";
import { Heading } from "./heading";
import { Text } from "./text";

interface HeroStat {
	label: string;
	sublabel?: string;
	value: ReactNode;
	highlight?: boolean;
}

interface HeroStep {
	title: string;
	description: string;
	icon?: ReactNode;
}

interface HeroSectionProps {
	eyebrow?: ReactNode;
	heading: ReactNode;
	description?: string;
	actions?: ReactNode;
	badge?: ReactNode;
	stats?: HeroStat[];
	steps?: HeroStep[];
	className?: string;
}

function HeroSection({
	eyebrow,
	heading,
	description,
	actions,
	badge,
	stats,
	steps,
	className,
}: HeroSectionProps) {
	return (
		<section
			className={cn("bg-background pt-12 pb-16 md:pt-16 md:pb-24", className)}
		>
			<div className="container">
				<div
					className={cn(
						"grid grid-cols-1 items-stretch gap-10",
						stats && stats.length > 0 && "lg:grid-cols-[1fr_340px] lg:gap-20",
					)}
				>
					{/* Content */}
					<div className="flex flex-col gap-8">
						{eyebrow}
						<Heading as="h1" size="3xl">
							{heading}
						</Heading>
						{description && <Text size="lg">{description}</Text>}
						{actions && (
							<div className="flex flex-wrap items-center gap-3 pt-4">
								{actions}
							</div>
						)}
						{badge}
					</div>

					{/* Stats */}
					{stats && stats.length > 0 && (
						<TooltipProvider delay={0} closeDelay={0}>
							<div className="grid grid-cols-2 gap-x-6 gap-y-6 lg:flex lg:flex-col lg:justify-between lg:gap-0">
								{stats.map((stat) => (
									<div key={stat.label}>
										<div className="flex items-center gap-1">
											<Eyebrow as="p" size="sm">
												{stat.label}
											</Eyebrow>
											{stat.sublabel && (
												<Tooltip>
													<TooltipTrigger
														aria-label={stat.sublabel}
														className="cursor-default text-muted-foreground transition-colors hover:text-foreground"
													>
														<Info className="size-3" />
													</TooltipTrigger>
													<TooltipPopup className="bg-muted" side="top">
														{stat.sublabel}
													</TooltipPopup>
												</Tooltip>
											)}
										</div>

										<div className="mt-1.5">
											<Heading
												as="p"
												size="lg"
												weight="light"
												tone={stat.highlight ? "primary" : "default"}
											>
												{stat.value}
											</Heading>
										</div>
									</div>
								))}
							</div>
						</TooltipProvider>
					)}
				</div>

				{/* Steps — anchored to bottom */}
				{steps && steps.length > 0 && (
					<div className="grid grid-cols-1 gap-4 pt-10 md:pt-24 md:grid-cols-3 md:grid-rows-[auto_1fr_auto_auto]">
						{steps.map((step, index) => {
							const stepNum = String(index + 1).padStart(2, "0");
							return (
								<div
									key={step.title}
									className="row-span-4 grid grid-rows-subgrid rounded-xl bg-card p-6 sm:p-8"
								>
									<div className="flex items-start justify-between">
										<span className="font-mono text-2xl tabular-nums text-muted-foreground/40">
											{stepNum}
										</span>
										{step.icon}
									</div>
									<div />
									<Heading as="h3" size="base">
										{step.title}
									</Heading>
									<Text size="sm">{step.description}</Text>
								</div>
							);
						})}
					</div>
				)}
			</div>
		</section>
	);
}

export { HeroSection, type HeroSectionProps, type HeroStat, type HeroStep };
