import {
	CalendarBlank,
	Coins,
	LinkSimple,
	UserPlus,
} from "@phosphor-icons/react";
import { Eyebrow, Heading, Text } from "ui";
import type { HowItWorksTranslations } from "@/lib/types";

interface HowItWorksProps {
	translations: HowItWorksTranslations;
}

const steps = [
	{ icon: LinkSimple, key: "share_link" as const },
	{ icon: UserPlus, key: "friend_deposits" as const },
	{ icon: Coins, key: "earn_yield" as const },
	{ icon: CalendarBlank, key: "duration" as const },
];

export function HowItWorks({ translations }: HowItWorksProps) {
	return (
		<div className="flex flex-col">
			<Eyebrow as="p">{translations.title}</Eyebrow>
			<div className="mt-4 grid flex-1 grid-cols-1 gap-4 sm:grid-cols-2">
				{steps.map((step, i) => (
					<div
						key={step.key}
						className="flex flex-col justify-between gap-6 rounded-2xl bg-card p-6"
					>
						<div className="flex items-start justify-between">
							<span className="font-display text-[40px] font-light leading-none tracking-tight text-foreground/15">
								{String(i + 1).padStart(2, "0")}
							</span>
							<step.icon
								className="size-7 text-muted-foreground"
								weight="duotone"
							/>
						</div>
						<div className="flex flex-col gap-1">
							<Heading as="h3" size="sm" weight="semibold">
								{translations.steps[step.key].title}
							</Heading>
							<Text size="sm">{translations.steps[step.key].description}</Text>
						</div>
					</div>
				))}
			</div>
		</div>
	);
}
