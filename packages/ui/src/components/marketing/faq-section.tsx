import { Minus, Plus } from "@phosphor-icons/react";
import {
	Accordion,
	AccordionItem,
	AccordionPanel,
	AccordionTrigger,
} from "@ui/components/ui/accordion";
import { Button } from "@ui/components/ui/button";
import { cn } from "@ui/lib/utils";
import type { ReactNode } from "react";
import { SectionIntro } from "./section-intro";

interface FAQItem {
	question: string;
	answer: string;
}

interface FaqSectionProps {
	eyebrow?: string;
	heading: ReactNode;
	headingSize?: "lg" | "2xl";
	description?: string;
	contactLink?: { label: string; href?: string; onClick?: () => void };
	aside?: ReactNode;
	items: FAQItem[];
	className?: string;
	defaultValue?: number[];
}

function FaqSection({
	eyebrow,
	heading,
	headingSize,
	description,
	contactLink,
	aside,
	items,
	className,
	defaultValue,
}: FaqSectionProps) {
	return (
		<section className={cn("bg-card py-14 md:py-32", className)}>
			<div className="container">
				<div className="flex flex-col gap-12 lg:flex-row lg:gap-28">
					{/* Left column */}
					<div className="flex shrink-0 flex-col gap-10 lg:w-[360px]">
						<SectionIntro
							description={description}
							eyebrow={eyebrow}
							heading={heading}
							headingSize={headingSize}
						/>
						{contactLink && (
							<div>
								<Button
									colorScheme="secondary"
									onClick={contactLink.onClick}
									render={
										contactLink.href ? (
											// biome-ignore lint/a11y/useAnchorContent: content provided by Button children
											<a href={contactLink.href} />
										) : undefined
									}
									variant="soft"
								>
									{contactLink.label}
								</Button>
							</div>
						)}
						{aside}
					</div>

					{/* Right column */}
					<Accordion
						className="flex-1 gap-0"
						defaultValue={defaultValue ?? [0]}
					>
						{items.map((item, index) => (
							<AccordionItem
								key={item.question}
								value={index}
								className="rounded-none border-none bg-transparent"
							>
								<AccordionTrigger
									className="items-center gap-5 py-4 text-lg font-normal flex-row-reverse justify-end"
									indicator={
										<span className="flex size-5 shrink-0 items-center justify-center text-muted-foreground transition-colors [[data-panel-open]_&]:text-foreground">
											<Plus
												weight="bold"
												className="size-4 [[data-panel-open]_&]:hidden"
											/>
											<Minus
												weight="bold"
												className="hidden size-4 [[data-panel-open]_&]:block"
											/>
										</span>
									}
								>
									{item.question}
								</AccordionTrigger>
								<AccordionPanel className="pb-6 pl-10 text-base leading-relaxed">
									{item.answer}
								</AccordionPanel>
							</AccordionItem>
						))}
					</Accordion>
				</div>
			</div>
		</section>
	);
}

export { type FAQItem, FaqSection, type FaqSectionProps };
