import { Head, Link, usePage } from "@inertiajs/react";
import { CaretRight, CurrencyDollar, PiggyBank } from "@phosphor-icons/react";
import {
	AnimatedNumber,
	Badge,
	Card,
	CardContent,
	Eyebrow,
	PageHeader,
	Skeleton,
	StatCard,
	StatCardGroup,
	TokenPair,
	type VaultTokenType,
} from "ui";
import { useAccount } from "wagmi";
import { ConnectWalletBanner } from "@/components/connect-wallet-banner";
import { LifetimeEarningsCard } from "@/components/lifetime-earnings-card";
import { TransactionHistory } from "@/components/transaction-history";
import {
	type ContractInfo,
	usePortfolioPositions,
	type VaultPosition,
} from "@/hooks/use-portfolio-positions";
import Layout from "@/layouts/app-layout";
import { useExchangeRates } from "@/lib/exchange-rates";
import type { MetricsTranslations, PortfolioTranslations } from "@/lib/types";
import { formatUsdCompact } from "@/lib/utils";
import {
	formatTokenAmount,
	parseFormattedNumber,
	TOKEN_DECIMALS,
} from "@/onchain";

const ASSET_TOKEN_MAP: Record<string, VaultTokenType> = {
	USDC: "usdc",
	USDT: "usdt",
	wBTC: "wbtc",
};

interface LifetimeEarnings {
	total_wbtc_earned: number;
	usd_value: number;
}

interface PortfolioProps {
	contracts: ContractInfo[];
	lifetimeEarnings: LifetimeEarnings;
	translations: PortfolioTranslations;
	txHistoryPageSize?: number;
	[key: string]: unknown;
}

function SummaryCards({
	positions,
	totalClaimable,
	lifetimeEarnings,
	isLoading,
	translations,
	lifetimeEarningsTranslations,
}: {
	positions: VaultPosition[];
	totalClaimable: bigint;
	lifetimeEarnings: LifetimeEarnings;
	isLoading: boolean;
	translations: PortfolioTranslations;
	lifetimeEarningsTranslations: MetricsTranslations["lifetime_earnings"];
}) {
	const { isConnected } = useAccount();
	const { toUsdAtPar, toUsd } = useExchangeRates();

	let totalDepositedUsd = 0;
	for (const pos of positions) {
		const amount = parseFormattedNumber(
			formatTokenAmount(pos.balance, pos.contract.decimals),
		);
		totalDepositedUsd += toUsdAtPar(
			amount,
			pos.contract.underlying_asset as "USDC" | "USDT",
		);
	}

	const claimableWbtcNumber = parseFormattedNumber(
		formatTokenAmount(totalClaimable, TOKEN_DECIMALS.wBTC, 8),
	);
	const claimableUsd = toUsd(claimableWbtcNumber, "wBTC");
	const showSkeleton = !isConnected || isLoading;

	return (
		<StatCardGroup columns={3}>
			<StatCard
				label={translations.page.cards.total_deposited}
				icon={CurrencyDollar}
				value={showSkeleton ? "" : formatUsdCompact(totalDepositedUsd)}
				secondary={
					showSkeleton
						? undefined
						: translations.page.cards.total_deposited_subtitle
				}
				loading={showSkeleton}
			/>

			<StatCard
				label={translations.page.cards.claimable_rewards}
				icon={PiggyBank}
				tone="primary"
				value={
					showSkeleton ? (
						""
					) : (
						<AnimatedNumber value={claimableWbtcNumber} decimals={8} />
					)
				}
				unit="wBTC"
				secondary={showSkeleton ? undefined : `≈ $${claimableUsd.toFixed(2)}`}
				loading={showSkeleton}
			/>

			{/* Lifetime Earnings */}
			<LifetimeEarningsCard
				baseLifetimeEarnings={{
					totalWbtcEarned: lifetimeEarnings.total_wbtc_earned,
					usdValue: lifetimeEarnings.usd_value,
				}}
				translations={lifetimeEarningsTranslations}
				isLoading={isLoading}
			/>
		</StatCardGroup>
	);
}

function PositionRow({
	position,
	translations,
}: {
	position: VaultPosition;
	translations: PortfolioTranslations;
}) {
	const { contract, balance, claimable } = position;

	const balanceFormatted = formatTokenAmount(balance, contract.decimals);
	const claimableFormatted = formatTokenAmount(
		claimable,
		TOKEN_DECIMALS.wBTC,
		8,
	);

	const providers = position.providers
		.filter((p) => p.weight_bps > 0)
		.map((p) => p.name);

	const vaultLabel = `${contract.underlying_asset} \u2192 wBTC Vault`;

	return (
		<Link
			href={`/vaults/${contract.slug}?from=portfolio`}
			className="flex items-center gap-4 rounded-lg bg-card p-4 transition-colors hover:bg-card-hover hover:shadow-card-hover"
		>
			<TokenPair
				sourceToken={ASSET_TOKEN_MAP[contract.underlying_asset] ?? "usdc"}
				targetToken="wbtc"
				size={36}
			/>

			<div className="min-w-0 flex-1">
				<div className="flex items-center gap-2">
					<span className="font-medium">{vaultLabel}</span>
					<Badge variant="outline">V{contract.version}</Badge>
					{!contract.active && (
						<Badge variant="warning">
							{translations.page.positions.deprecated}
						</Badge>
					)}
				</div>
				{providers.length > 0 && (
					<p className="mt-0.5 text-xs text-muted-foreground">
						{providers.join(" · ")}
					</p>
				)}
			</div>

			<div className="hidden text-right sm:block">
				<div className="font-medium tabular-nums">
					{balanceFormatted}{" "}
					<span className="text-muted-foreground">
						{contract.underlying_asset}
					</span>
				</div>
				{contract.current_apy != null && (
					<p className="text-xs text-muted-foreground">
						{contract.current_apy.toFixed(2)}% {translations.page.positions.apy}
					</p>
				)}
			</div>

			<div className="hidden text-right sm:block">
				<div className="font-medium tabular-nums text-primary">
					{claimableFormatted}{" "}
					<span className="text-muted-foreground">wBTC</span>
				</div>
				<p className="text-xs text-muted-foreground">
					{translations.page.positions.claimable}
				</p>
			</div>

			<CaretRight className="size-5 shrink-0 text-muted-foreground" />
		</Link>
	);
}

function ActivePositions({
	positions,
	isLoading,
	translations,
}: {
	positions: VaultPosition[];
	isLoading: boolean;
	translations: PortfolioTranslations;
}) {
	const { isConnected } = useAccount();

	return (
		<section>
			<Eyebrow as="h2" className="mb-3">
				{translations.page.sections.active_positions}
			</Eyebrow>
			<div className="space-y-2">
				{!isConnected || isLoading ? (
					<>
						<Skeleton className="h-[76px] w-full rounded-lg" />
						<Skeleton className="h-[76px] w-full rounded-lg" />
					</>
				) : positions.length === 0 ? (
					<Card>
						<CardContent className="py-8 text-center text-sm text-muted-foreground">
							{translations.page.positions.empty_state}
						</CardContent>
					</Card>
				) : (
					positions.map((pos) => (
						<PositionRow
							key={pos.contract.slug}
							position={pos}
							translations={translations}
						/>
					))
				)}
			</div>
		</section>
	);
}

export default function Portfolio() {
	const {
		contracts,
		lifetimeEarnings,
		translations,
		txHistoryPageSize = 10,
	} = usePage<PortfolioProps>().props;

	const { positions, totalClaimable, isLoading } =
		usePortfolioPositions(contracts);

	return (
		<Layout translations={translations}>
			<Head title={translations.page.title} />

			<PageHeader
				title={translations.page.title}
				description={translations.page.subtitle}
			/>

			<ConnectWalletBanner
				translations={translations.page.connect_banner}
				connectLabel={translations.navigation.connect_wallet}
			/>

			<SummaryCards
				positions={positions}
				totalClaimable={totalClaimable}
				lifetimeEarnings={lifetimeEarnings}
				isLoading={isLoading}
				translations={translations}
				lifetimeEarningsTranslations={translations.components.lifetime_earnings}
			/>

			<ActivePositions
				positions={positions}
				isLoading={isLoading}
				translations={translations}
			/>

			<section>
				<Eyebrow as="h2" className="mb-3">
					{translations.page.sections.recent_activity}
				</Eyebrow>
				<TransactionHistory
					translations={translations.components.transaction_history}
					pageSize={txHistoryPageSize}
				/>
			</section>
		</Layout>
	);
}
