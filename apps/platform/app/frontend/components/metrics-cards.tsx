import { Info, PiggyBank, Wallet } from "@phosphor-icons/react";
import {
	AnimatedNumber,
	Card,
	CardContent,
	CardHeader,
	CardTitle,
	Skeleton,
	StatCard,
	Tooltip,
	TooltipContent,
	TooltipProvider,
	TooltipTrigger,
} from "ui";
import { useAccount } from "wagmi";
import { CurrentApyCard } from "@/components/current-apy-card";
import { LifetimeEarningsCard } from "@/components/lifetime-earnings-card";
import { useExchangeRates } from "@/lib/exchange-rates";
import type { CurrentApyTranslations, MetricsTranslations } from "@/lib/types";
import {
	formatTokenAmount,
	parseFormattedNumber,
	TOKEN_DECIMALS,
} from "@/onchain";
import { useVaults } from "@/onchain/vault-context";

/**
 * Lifetime earnings data from backend (data warehouse)
 * This is passed from Rails controller, not fetched from chain
 */
interface LifetimeEarningsProps {
	/** Total wBTC earned since account creation */
	totalWbtcEarned: number;
	/** USD value at time of earnings (historical) */
	usdValue: number;
}

interface MetricsCardsProps {
	/** Lifetime earnings from backend data warehouse */
	lifetimeEarnings: LifetimeEarningsProps;
	translations: {
		metrics: MetricsTranslations;
		current_apy: CurrentApyTranslations;
	};
	yieldFeePercentage?: number;
}

export function MetricsCards({
	lifetimeEarnings,
	translations,
	yieldFeePercentage,
}: MetricsCardsProps) {
	const { isConnected } = useAccount();
	const { toUsd, toUsdAtPar } = useExchangeRates();

	// Use shared vault context (provided by VaultProvider in dashboard)
	const { usdcVault, usdtVault, isLoading } = useVaults();
	const showSkeleton = !isConnected || isLoading;

	// Deposited balances from vaults (as numbers for display)
	const depositedUsdc = usdcVault.position
		? parseFormattedNumber(
				formatTokenAmount(usdcVault.position.balance, TOKEN_DECIMALS.USDC),
			)
		: 0;
	const depositedUsdt = usdtVault.position
		? parseFormattedNumber(
				formatTokenAmount(usdtVault.position.balance, TOKEN_DECIMALS.USDT),
			)
		: 0;

	// Claimable wBTC yield (combined from both vaults)
	const claimableWbtc =
		(usdcVault.position?.claimableYield ?? 0n) +
		(usdtVault.position?.claimableYield ?? 0n);
	const claimableWbtcNumber = parseFormattedNumber(
		formatTokenAmount(claimableWbtc, TOKEN_DECIMALS.wBTC, 8),
	);

	const balances = [
		{ asset: "USDC", amount: depositedUsdc },
		{ asset: "USDT", amount: depositedUsdt },
		{ asset: "wBTC", amount: claimableWbtcNumber, decimals: 8 },
	];

	// Total USD value at 1:1 for stables
	const totalUsd =
		toUsdAtPar(depositedUsdc, "USDC") +
		toUsdAtPar(depositedUsdt, "USDT") +
		toUsdAtPar(claimableWbtcNumber, "wBTC");
	const marketTotalUsd =
		toUsd(depositedUsdc, "USDC") +
		toUsd(depositedUsdt, "USDT") +
		toUsd(claimableWbtcNumber, "wBTC");
	const marketTotalUsdFormatted = new Intl.NumberFormat("en-US", {
		style: "currency",
		currency: "USD",
		minimumFractionDigits: 2,
		maximumFractionDigits: 2,
	}).format(marketTotalUsd);

	return (
		<TooltipProvider>
			<div className="grid gap-3 sm:grid-cols-2 sm:gap-4 lg:grid-cols-4">
				{/* Current APY - fetches live data with loading state */}
				<CurrentApyCard
					translations={translations.current_apy}
					yieldFeePercentage={yieldFeePercentage}
				/>

				{/* Balances */}
				<Card>
					<CardHeader className="flex flex-row items-center justify-between pb-2">
						<CardTitle className="text-sm font-medium text-muted-foreground">
							{translations.metrics.balances}
						</CardTitle>
						<Wallet className="size-4 text-muted-foreground" />
					</CardHeader>
					<CardContent>
						<div className="space-y-1.5">
							{balances.map((b) => (
								<div
									key={b.asset}
									className="flex items-center justify-between text-sm"
								>
									<span className="text-muted-foreground">{b.asset}</span>
									{!isConnected || isLoading ? (
										<Skeleton className="h-4 w-16" />
									) : (
										<AnimatedNumber
											value={b.amount}
											decimals={b.decimals ?? 2}
											className="font-medium tabular-nums"
										/>
									)}
								</div>
							))}
							<div className="flex items-center justify-between border-t border-foreground/5 pt-1.5 text-sm">
								<div className="flex items-center gap-1">
									<span className="text-muted-foreground">
										{translations.metrics.total}
									</span>
									{!isConnected || isLoading ? null : (
										<Tooltip>
											<TooltipTrigger>
												<Info className="size-3.5 cursor-help text-muted-foreground/60" />
											</TooltipTrigger>
											<TooltipContent>
												<div className="space-y-1 text-xs">
													<p>
														{translations.metrics.total_tooltip_title.replace(
															"%{amount}",
															marketTotalUsdFormatted,
														)}
													</p>
													<p>{translations.metrics.total_tooltip_usdc}</p>
													<p>{translations.metrics.total_tooltip_disclaimer}</p>
													<a
														href="https://docs.ern.app"
														target="_blank"
														rel="noopener noreferrer"
														className="font-medium text-primary hover:underline"
													>
														{translations.metrics.total_help_link}
													</a>
												</div>
											</TooltipContent>
										</Tooltip>
									)}
								</div>
								{!isConnected || isLoading ? (
									<Skeleton className="h-4 w-20" />
								) : (
									<AnimatedNumber
										value={totalUsd}
										decimals={2}
										prefix="$"
										className="font-semibold tabular-nums"
									/>
								)}
							</div>
						</div>
					</CardContent>
				</Card>

				{/* Current Earnings (claimable wBTC) */}
				<StatCard
					label={translations.metrics.current_earnings.title}
					icon={PiggyBank}
					tone="primary"
					tooltip={translations.metrics.current_earnings.tooltip}
					value={
						showSkeleton ? (
							""
						) : (
							<AnimatedNumber value={claimableWbtcNumber} decimals={8} />
						)
					}
					unit="wBTC"
					secondary={
						showSkeleton
							? undefined
							: `≈ $${toUsd(claimableWbtcNumber, "wBTC").toFixed(2)}`
					}
					loading={showSkeleton}
				/>

				<LifetimeEarningsCard
					baseLifetimeEarnings={lifetimeEarnings}
					translations={translations.metrics.lifetime_earnings}
					isLoading={isLoading}
				/>
			</div>
		</TooltipProvider>
	);
}
