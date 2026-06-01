import { PiggyBank } from "@phosphor-icons/react";
import { useCallback, useEffect, useRef, useState } from "react";
import { AnimatedNumber, cn, StatCard, ToggleGroup, ToggleGroupItem } from "ui";
import { useAccount } from "wagmi";
import type { MetricsTranslations } from "@/lib/types";
import { apiFetch } from "@/lib/utils";

export type EarningsPeriod = "7d" | "30d" | "3m" | "lifetime";

export interface LifetimeEarningsDisplay {
	totalWbtcEarned: number;
	usdValue: number;
}

interface LifetimeEarningsCardProps {
	baseLifetimeEarnings: LifetimeEarningsDisplay;
	translations: MetricsTranslations["lifetime_earnings"];
	isLoading: boolean;
}

export function LifetimeEarningsCard({
	baseLifetimeEarnings,
	translations,
	isLoading,
}: LifetimeEarningsCardProps) {
	const { isConnected, address } = useAccount();

	const [period, setPeriod] = useState<EarningsPeriod>("lifetime");
	const [periodEarnings, setPeriodEarnings] =
		useState<LifetimeEarningsDisplay | null>(null);
	const [isPeriodLoading, setIsPeriodLoading] = useState(false);

	const periodFetchControllerRef = useRef<AbortController | null>(null);

	const fetchPeriodEarnings = useCallback(
		async (selectedPeriod: EarningsPeriod) => {
			periodFetchControllerRef.current?.abort();

			if (selectedPeriod === "lifetime") {
				setPeriodEarnings(null);
				setIsPeriodLoading(false);
				return;
			}

			const controller = new AbortController();
			periodFetchControllerRef.current = controller;

			setIsPeriodLoading(true);
			try {
				const response = await apiFetch(
					`/api/earnings?period=${selectedPeriod}`,
					{ signal: controller.signal },
				);
				if (controller.signal.aborted) return;
				if (response.ok) {
					const data = await response.json();
					setPeriodEarnings({
						totalWbtcEarned: data.total_wbtc_earned,
						usdValue: data.usd_value,
					});
				}
			} catch (error) {
				if (error instanceof DOMException && error.name === "AbortError")
					return;
				throw error;
			} finally {
				if (!controller.signal.aborted) {
					setIsPeriodLoading(false);
				}
			}
		},
		[],
	);

	const handlePeriodChange = useCallback(
		(value: string) => {
			const newPeriod = value as EarningsPeriod;
			setPeriod(newPeriod);
			fetchPeriodEarnings(newPeriod);
		},
		[fetchPeriodEarnings],
	);

	// biome-ignore lint/correctness/useExhaustiveDependencies: period changes handled by handlePeriodChange, not this effect
	useEffect(() => {
		periodFetchControllerRef.current?.abort();
		setPeriodEarnings(null);
		if (isConnected && period !== "lifetime") {
			fetchPeriodEarnings(period);
		}
	}, [isConnected, address, fetchPeriodEarnings]);

	const displayedEarnings = periodEarnings ?? baseLifetimeEarnings;
	const showSkeleton = !isConnected || isLoading;

	return (
		<div
			className={cn(
				"transition-opacity duration-200",
				isPeriodLoading ? "opacity-50" : "opacity-100",
			)}
		>
			<StatCard
				label={translations.title}
				icon={PiggyBank}
				tone="primary"
				tooltip={translations.tooltip}
				value={
					showSkeleton ? undefined : (
						<AnimatedNumber
							value={displayedEarnings.totalWbtcEarned}
							decimals={8}
						/>
					)
				}
				unit="wBTC"
				secondary={
					showSkeleton
						? undefined
						: `≈ $${displayedEarnings.usdValue.toFixed(2)}`
				}
				loading={showSkeleton}
				footer={
					isConnected ? (
						<ToggleGroup
							value={[period]}
							onValueChange={(v) => v[0] && handlePeriodChange(v[0])}
							size="xs"
						>
							<ToggleGroupItem value="7d">7d</ToggleGroupItem>
							<ToggleGroupItem value="30d">30d</ToggleGroupItem>
							<ToggleGroupItem value="3m">3m</ToggleGroupItem>
							<ToggleGroupItem value="lifetime">All</ToggleGroupItem>
						</ToggleGroup>
					) : undefined
				}
			/>
		</div>
	);
}
