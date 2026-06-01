import { Info, TrendUp, WarningCircle } from "@phosphor-icons/react";
import { useQuery } from "@tanstack/react-query";
import {
	Card,
	CardContent,
	CardHeader,
	CardTitle,
	Skeleton,
	Tooltip,
	TooltipContent,
	TooltipTrigger,
} from "ui";
import { getSupplyApy, type SupplyApyData } from "@/lib/supply-apy";
import type { CurrentApyTranslations } from "@/lib/types";

// Cache for 1 hour (same as the module's internal cache)
const STALE_TIME = 60 * 60 * 1000;

interface CurrentApyCardProps {
	translations: CurrentApyTranslations;
	yieldFeePercentage?: number;
}

export function CurrentApyCard({
	translations,
	yieldFeePercentage = 10,
}: CurrentApyCardProps) {
	const { data, isLoading, isError, error } = useQuery<SupplyApyData>({
		queryKey: ["supply-apy"],
		queryFn: getSupplyApy,
		staleTime: STALE_TIME,
		refetchOnWindowFocus: false,
	});

	return (
		<Card>
			<CardHeader className="flex flex-row items-center justify-between pb-2">
				<div className="flex items-center gap-1.5">
					<CardTitle className="text-sm font-medium text-muted-foreground">
						{translations.title}
					</CardTitle>
					<Tooltip>
						<TooltipTrigger>
							<Info className="size-3.5 cursor-help text-muted-foreground/60" />
						</TooltipTrigger>
						<TooltipContent>
							<p className="text-xs">{translations.tooltip}</p>
						</TooltipContent>
					</Tooltip>
				</div>
				<TrendUp className="size-4 text-success" />
			</CardHeader>
			<CardContent>
				{isLoading ? (
					<CurrentApyCardSkeleton />
				) : isError ? (
					<CurrentApyCardError
						error={error}
						errorMessage={translations.error}
					/>
				) : data ? (
					<CurrentApyCardContent
						data={data}
						yieldFeePercentage={yieldFeePercentage}
					/>
				) : null}
			</CardContent>
		</Card>
	);
}

function CurrentApyCardContent({
	data,
	yieldFeePercentage,
}: {
	data: SupplyApyData;
	yieldFeePercentage: number;
}) {
	// Validate and clamp yieldFeePercentage: treat non-finite/NaN as 0, then clamp to 0-100
	const clampedYieldFeePercentage = Math.max(
		0,
		Math.min(100, Number.isFinite(yieldFeePercentage) ? yieldFeePercentage : 0),
	);

	// Subtract fee percentage from each yield
	const usdcYield = Math.max(
		0,
		data.usdc * (1 - clampedYieldFeePercentage / 100),
	);
	const usdtYield = Math.max(
		0,
		data.usdt * (1 - clampedYieldFeePercentage / 100),
	);

	return (
		<div className="space-y-2">
			<div className="flex items-center justify-between">
				<span className="text-xs text-muted-foreground">USDC</span>
				<span className="text-lg font-semibold tabular-nums">
					{usdcYield.toFixed(2)}%
				</span>
			</div>
			<div className="flex items-center justify-between">
				<span className="text-xs text-muted-foreground">USDT</span>
				<span className="text-lg font-semibold tabular-nums">
					{usdtYield.toFixed(2)}%
				</span>
			</div>
		</div>
	);
}

function CurrentApyCardSkeleton() {
	return (
		<div className="space-y-2">
			<div className="flex items-center justify-between">
				<Skeleton className="h-4 w-12" />
				<Skeleton className="h-6 w-16" />
			</div>
			<div className="flex items-center justify-between">
				<Skeleton className="h-4 w-12" />
				<Skeleton className="h-6 w-16" />
			</div>
		</div>
	);
}

function CurrentApyCardError({
	error,
	errorMessage,
}: {
	error: Error;
	errorMessage: string;
}) {
	// Log error for debugging, show generic message to user
	console.error("Failed to fetch supply APY:", error.message);

	return (
		<div className="flex items-center gap-2 text-sm text-destructive">
			<WarningCircle className="size-4" />
			<span>{errorMessage}</span>
		</div>
	);
}
