import { ArrowRight } from "@phosphor-icons/react";
import { Button } from "@ui/components/ui/button";
import { cn } from "@ui/lib/utils";
import type { ReactNode } from "react";
import { Eyebrow } from "./eyebrow";
import { Heading } from "./heading";
import { Text } from "./text";

interface SectionIntroCta {
	href: string;
	label: string;
	icon?: ReactNode;
}

interface SectionIntroProps {
	eyebrow?: string;
	heading: ReactNode;
	/** Controls the heading size — defaults to "lg" */
	headingSize?: "lg" | "2xl";
	description?: ReactNode;
	cta?: SectionIntroCta;
	className?: string;
}

function SectionIntro({
	eyebrow,
	heading,
	headingSize = "lg",
	description,
	cta,
	className,
}: SectionIntroProps) {
	const ctaRender = cta ? (
		// biome-ignore lint/a11y/useAnchorContent: content is provided by Button children merged onto the render anchor.
		<a href={cta.href} />
	) : undefined;

	return (
		<div className={cn("flex flex-col gap-6", className)}>
			{eyebrow && <Eyebrow as="p">{eyebrow}</Eyebrow>}
			<Heading as="h2" size={headingSize}>
				{heading}
			</Heading>
			{description && <Text>{description}</Text>}
			{cta && (
				<Button
					colorScheme="primary"
					className="justify-start"
					render={ctaRender}
					variant="link"
				>
					{cta.label}
					{cta.icon ?? <ArrowRight className="size-3.5" />}
				</Button>
			)}
		</div>
	);
}

export { SectionIntro, type SectionIntroCta, type SectionIntroProps };
