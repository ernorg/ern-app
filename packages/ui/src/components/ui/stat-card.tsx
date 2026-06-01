import { Info, TrendDown, TrendUp } from "@phosphor-icons/react";
import { cn } from "@ui/lib/utils";
import { TokenBTC, TokenUSDC, TokenUSDT, TokenWBTC } from "@web3icons/react";
import { cva } from "class-variance-authority";
import { Children } from "react";
import { Eyebrow } from "./eyebrow";
import { Heading } from "./heading";
import { Skeleton } from "./skeleton";
import { Text } from "./text";
import { Tooltip, TooltipPopup, TooltipTrigger } from "./tooltip";

// Token icon map
const tokenIcons = {
	btc: TokenBTC,
	usdc: TokenUSDC,
	usdt: TokenUSDT,
	wbtc: TokenWBTC,
} as const;

type TokenType = keyof typeof tokenIcons;

const statCardToneVariants = cva("", {
	variants: {
		tone: {
			default: "",
			primary: "text-primary",
			success: "text-success",
		},
	},
	defaultVariants: {
		tone: "default",
	},
});

interface StatCardProps {
	/** Label displayed as eyebrow text */
	label: string;
	/** Phosphor icon component rendered top-right */
	icon?: React.ComponentType<{
		className?: string;
		weight?: "thin" | "light" | "regular" | "bold" | "fill" | "duotone";
	}>;
	/** Token circle icon — overrides icon when provided */
	token?: TokenType;
	/** Colors the value text and icon */
	tone?: "default" | "primary" | "success";
	/** Tooltip text shown on info icon next to label */
	tooltip?: string;
	/** The main value — use AnimatedNumber for animations */
	value: React.ReactNode;
	/** Unit suffix displayed next to value (e.g., "wBTC", "USDC") */
	unit?: string;
	/** Secondary text below value (e.g., "≈ $25.48") */
	secondary?: string;
	/** Trend indicator next to secondary value */
	trend?: { direction: "up" | "down"; label?: string };
	/** Footer slot — accepts ToggleGroup, Button, or custom ReactNode */
	footer?: React.ReactNode;
	/** Show skeleton loading state */
	loading?: boolean;
	/** Additional className for layout positioning only */
	className?: string;
}

function StatCard({
	label,
	icon: Icon,
	token,
	tone = "default",
	tooltip,
	value,
	unit,
	secondary,
	trend,
	footer,
	loading = false,
	className,
}: StatCardProps) {
	const TokenIcon = token ? tokenIcons[token] : null;

	return (
		<div className={cn("relative rounded-2xl bg-card p-5 sm:p-6", className)}>
			{/* Icon — absolute top-right so it never affects content flow */}
			{TokenIcon ? (
				<span className="absolute right-5 top-5 flex size-7 items-center justify-center sm:right-6 sm:top-6">
					<TokenIcon variant="background" size={28} className="rounded-full" />
				</span>
			) : Icon ? (
				<span
					className={cn(
						"absolute right-5 top-5 flex size-7 items-center justify-center sm:right-6 sm:top-6",
						statCardToneVariants({ tone }),
					)}
				>
					<Icon className="size-6" weight="duotone" />
				</span>
			) : null}

			{/* Label — pr-10 prevents overlap with absolute icon */}
			<div className="flex items-center gap-1.5 pr-10">
				<Eyebrow as="span" size="sm">
					{label}
				</Eyebrow>
				{tooltip && (
					<Tooltip>
						<TooltipTrigger className="cursor-help text-muted-foreground transition-colors hover:text-foreground">
							<Info className="size-4" weight="duotone" />
						</TooltipTrigger>
						<TooltipPopup>{tooltip}</TooltipPopup>
					</Tooltip>
				)}
			</div>

			{/* Value */}
			<div className="mt-3">
				{loading ? (
					<Skeleton className="h-7 w-28" />
				) : (
					<div className="flex items-baseline gap-1.5">
						<Heading
							as="span"
							size="sm"
							weight="semibold"
							tone={tone === "primary" ? "primary" : "default"}
							className={cn(
								"tabular-nums",
								tone === "success" && "text-success",
							)}
						>
							{value}
						</Heading>
						{unit && (
							<Text as="span" size="sm">
								{unit}
							</Text>
						)}
					</div>
				)}
			</div>

			{/* Secondary + trend */}
			{(secondary || trend) && (
				<div className="mt-1">
					{loading ? (
						<Skeleton className="h-4 w-20" />
					) : (
						<div className="flex items-center gap-1.5">
							{secondary && (
								<Text as="span" size="sm">
									{secondary}
								</Text>
							)}
							{trend && (
								<span
									className={cn(
										"inline-flex items-center gap-0.5 font-medium text-sm",
										trend.direction === "up"
											? "text-success"
											: "text-destructive",
									)}
								>
									{trend.direction === "up" ? (
										<TrendUp className="size-3.5" weight="bold" />
									) : (
										<TrendDown className="size-3.5" weight="bold" />
									)}
									{trend.label}
								</span>
							)}
						</div>
					)}
				</div>
			)}

			{/* Footer — absolute bottom-right so it never affects card height */}
			{footer && !loading && (
				<div className="absolute right-5 bottom-5 sm:right-6 sm:bottom-6">
					{footer}
				</div>
			)}
		</div>
	);
}

// ---------- StatCardGroup ----------

const statCardGroupGridVariants = cva("grid gap-4", {
	variants: {
		columns: {
			2: "grid-cols-1 sm:grid-cols-2",
			3: "grid-cols-1 sm:grid-cols-2 lg:grid-cols-3",
			4: "grid-cols-1 sm:grid-cols-2 lg:grid-cols-4",
		},
	},
});

interface StatCardGroupProps {
	/** Section title */
	title?: string;
	/** Actions rendered in the header right side */
	action?: React.ReactNode;
	/** Number of grid columns (default: auto based on children count) */
	columns?: 2 | 3 | 4;
	/** StatCard children */
	children: React.ReactNode;
	/** Additional className */
	className?: string;
}

function StatCardGroup({
	title,
	action,
	columns,
	children,
	className,
}: StatCardGroupProps) {
	const resolvedColumns =
		columns ?? (Math.min(Children.count(children), 4) as 2 | 3 | 4);

	return (
		<div className={cn(className)}>
			{(title || action) && (
				<div className="mb-4 flex items-center justify-between">
					{title && (
						<Heading as="p" size="sm" weight="medium">
							{title}
						</Heading>
					)}
					{action && <div className="flex items-center gap-2">{action}</div>}
				</div>
			)}
			<div className={statCardGroupGridVariants({ columns: resolvedColumns })}>
				{children}
			</div>
		</div>
	);
}

export {
	StatCard,
	StatCardGroup,
	statCardToneVariants,
	statCardGroupGridVariants,
	type StatCardProps,
	type StatCardGroupProps,
	type TokenType,
};
