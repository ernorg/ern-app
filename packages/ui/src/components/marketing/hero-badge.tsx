import { ArrowUpRight } from "@phosphor-icons/react";
import { cn } from "@ui/lib/utils";
import type { ReactNode } from "react";

const iconToneClass = {
	default: "text-muted-foreground",
	primary: "text-primary",
	emerald: "text-accent-emerald",
	blue: "text-accent-blue",
} as const;

type HeroBadgeTone = keyof typeof iconToneClass;

interface HeroBadgeProps {
	icon?: ReactNode;
	label: string;
	href: string;
	tone?: HeroBadgeTone;
	className?: string;
}

function HeroBadge({
	icon,
	label,
	href,
	tone = "default",
	className,
}: HeroBadgeProps) {
	return (
		<a
			href={href}
			target="_blank"
			rel="noopener noreferrer"
			className={cn(
				"inline-flex w-fit items-center gap-2 rounded-full bg-foreground/10 px-3 py-1.5 font-mono text-[11px] font-medium uppercase tracking-[0.12em] text-foreground/70 transition-colors hover:bg-foreground/15 hover:text-foreground",
				className,
			)}
		>
			{icon && <span className={iconToneClass[tone]}>{icon}</span>}
			<span>{label}</span>
			<ArrowUpRight className="size-3 text-muted-foreground/60" />
		</a>
	);
}

export { HeroBadge, type HeroBadgeProps, type HeroBadgeTone };
