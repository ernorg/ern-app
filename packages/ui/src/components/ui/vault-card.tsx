import { cn } from "@ui/lib/utils";
import {
	NetworkEthereum,
	TokenBTC,
	TokenUSDC,
	TokenUSDT,
	TokenWBTC,
} from "@web3icons/react";
import { Badge } from "./badge";
import { Eyebrow } from "./eyebrow";
import { Heading } from "./heading";
import { Text } from "./text";

const vaultTokenIcons = {
	btc: TokenBTC,
	usdc: TokenUSDC,
	usdt: TokenUSDT,
	wbtc: TokenWBTC,
} as const;

type VaultTokenType = keyof typeof vaultTokenIcons;

const PROVIDER_COLORS: Record<string, string> = {
	aave: "#998eff",
	spark: "#fb4ab9",
	hodl: "#e8612d",
};

const FALLBACK_COLORS = [
	"bg-primary",
	"bg-accent-blue",
	"bg-accent-emerald",
	"bg-accent-violet",
	"bg-accent-amber",
];

function allocationColor(name: string, fallbackIndex: number) {
	const key = name.toLowerCase();
	for (const [provider, hex] of Object.entries(PROVIDER_COLORS)) {
		if (key.includes(provider)) return { style: hex };
	}
	return { className: FALLBACK_COLORS[fallbackIndex % FALLBACK_COLORS.length] };
}

function AllocationBar({
	allocations,
}: {
	allocations: VaultCardAllocation[];
}) {
	return (
		<>
			<div
				aria-hidden="true"
				className="flex h-1.5 w-full overflow-hidden rounded-full bg-foreground/5"
			>
				{allocations.map((a, i) => {
					const color = allocationColor(a.name, i);
					return (
						<div
							key={`bar-${a.name}-${i}`}
							className={cn(
								"h-full flex-none transition-[width]",
								"className" in color && color.className,
							)}
							style={{
								width: `${a.weight}%`,
								...("style" in color && { backgroundColor: color.style }),
							}}
						/>
					);
				})}
			</div>
			<div className="mt-1.5 flex flex-wrap gap-x-3 gap-y-1">
				{allocations.map((a, i) => {
					const color = allocationColor(a.name, i);
					return (
						<span
							key={`dot-${a.name}-${i}`}
							className="flex items-center gap-1.5 text-xs text-muted-foreground"
						>
							<span
								className={cn(
									"inline-block size-1.5 rounded-full",
									"className" in color && color.className,
								)}
								style={
									"style" in color
										? { backgroundColor: color.style }
										: undefined
								}
							/>
							{a.name} {a.weight.toFixed(0)}%
						</span>
					);
				})}
			</div>
		</>
	);
}

interface VaultCardAllocation {
	/** Provider display name */
	name: string;
	/** Weight as percentage 0–100 */
	weight: number;
}

interface VaultCardProps {
	/** Vault display name */
	name: string;
	/** Contract version */
	version: number;
	/** Deposit token key */
	sourceToken: VaultTokenType;
	/** Deposit token display label */
	sourceLabel: string;
	/** Reward token key */
	targetToken: VaultTokenType;
	/** Reward token display label */
	targetLabel: string;
	/** Current APY as percentage, null when unavailable */
	apy: number | null;
	/** Label for the APY metric */
	apyLabel: string;
	/** Formatted TVL string */
	tvl: string;
	/** Label for the TVL metric */
	tvlLabel: string;
	/** Network name */
	chain: string;
	/** Strategy provider allocations */
	allocations: VaultCardAllocation[];
	/** Optional section label above allocation */
	strategyLabel?: string;
	/** Mark as deprecated — uses muted background, no APY highlight */
	deprecated?: boolean;
	/** Compact horizontal row for secondary/deprecated vaults */
	compact?: boolean;
	/** Show as upcoming vault — hides metrics, shows Coming Soon badge */
	comingSoon?: boolean;
	/** CTA rendered below the header when `comingSoon` is true (e.g. email capture form) */
	comingSoonCta?: React.ReactNode;
	/** Layout-only className */
	className?: string;
}

function VaultCard({
	name,
	version,
	sourceToken,
	sourceLabel,
	targetToken,
	targetLabel,
	apy,
	apyLabel,
	tvl,
	tvlLabel,
	chain,
	allocations,
	strategyLabel,
	deprecated = false,
	compact = false,
	comingSoon = false,
	comingSoonCta,
	className,
}: VaultCardProps) {
	const SourceIcon = vaultTokenIcons[sourceToken];
	const TargetIcon = vaultTokenIcons[targetToken];
	const activeAllocs = allocations.filter((a) => a.weight > 0);

	if (comingSoon) {
		return (
			<div
				className={cn(
					"group relative flex flex-col rounded-2xl p-5 sm:p-6",
					"bg-card",
					className,
				)}
			>
				<div className="flex items-start justify-between">
					<div className="flex items-center gap-3">
						<div className="flex shrink-0 items-center">
							<span className="relative z-[1]">
								<SourceIcon
									variant="background"
									size={36}
									className="rounded-full"
								/>
							</span>
							<span className="-ml-2 rounded-full ring-2 ring-card">
								<TargetIcon
									variant="background"
									size={36}
									className="rounded-full"
								/>
							</span>
						</div>
						<div className="min-w-0">
							<Heading as="h3" size="sm" weight="medium" className="truncate">
								{name}
							</Heading>
							<Text as="p" size="sm">
								{sourceLabel} → {targetLabel}
							</Text>
						</div>
					</div>
					<Badge variant="info">Coming Soon</Badge>
				</div>
				{activeAllocs.length > 0 && (
					<div className="mt-5">
						{strategyLabel && (
							<Eyebrow as="p" size="sm" className="mb-1.5">
								{strategyLabel}
							</Eyebrow>
						)}
						<AllocationBar allocations={activeAllocs} />
					</div>
				)}
				{comingSoonCta && <div className="mt-5">{comingSoonCta}</div>}
			</div>
		);
	}

	if (compact) {
		return (
			<div
				className={cn(
					"group flex cursor-pointer items-center gap-4 rounded-2xl px-5 py-3.5 transition-colors sm:px-6",
					"bg-card",
					"hover:bg-card-hover hover:shadow-card-hover",
					className,
				)}
			>
				<div className="flex shrink-0 items-center">
					<span className="relative z-[1]">
						<SourceIcon
							variant="background"
							size={28}
							className="rounded-full"
						/>
					</span>
					<span className="-ml-1.5 rounded-full ring-2 ring-card">
						<TargetIcon
							variant="background"
							size={28}
							className="rounded-full"
						/>
					</span>
				</div>
				<div className="min-w-0 flex-1">
					<div className="flex items-center gap-2">
						<Heading as="h3" size="sm" weight="medium" className="truncate">
							{name}
						</Heading>
						<Badge variant="secondary">V{version}</Badge>
						{deprecated && <Badge variant="warning">Deprecated</Badge>}
					</div>
				</div>
				<div className="flex shrink-0 items-center gap-6">
					<div className="text-right">
						<Eyebrow as="p" size="sm">
							{tvlLabel}
						</Eyebrow>
						<Text as="p" size="sm" weight="medium" className="tabular-nums">
							{tvl}
						</Text>
					</div>
					<span className="hidden items-center gap-1.5 sm:flex">
						<NetworkEthereum variant="branded" size={14} />
						<Eyebrow as="span" size="sm">
							{chain}
						</Eyebrow>
					</span>
				</div>
			</div>
		);
	}

	return (
		<div
			className={cn(
				"group relative flex cursor-pointer flex-col rounded-2xl p-5 transition-colors sm:p-6",
				"bg-card",
				"hover:bg-card-hover hover:shadow-card-hover",
				className,
			)}
		>
			{/* ── Header: tokens + version ───────────── */}
			<div className="flex items-start justify-between">
				<div className="flex items-center gap-3">
					<div className="flex shrink-0 items-center">
						<span className="relative z-[1]">
							<SourceIcon
								variant="background"
								size={36}
								className="rounded-full"
							/>
						</span>
						<span className="-ml-2 rounded-full ring-2 ring-card">
							<TargetIcon
								variant="background"
								size={36}
								className="rounded-full"
							/>
						</span>
					</div>
					<div className="min-w-0">
						<Heading as="h3" size="sm" weight="medium" className="truncate">
							{name}
						</Heading>
						<Text as="p" size="sm">
							{sourceLabel} → {targetLabel}
						</Text>
					</div>
				</div>
				<div className="flex items-center gap-1.5">
					{deprecated && <Badge variant="warning">Deprecated</Badge>}
					<Badge variant="secondary">V{version}</Badge>
				</div>
			</div>

			{/* ── Hero metric: APY ───────────────────── */}
			<div className="mt-5">
				<Eyebrow as="p" size="sm">
					{apyLabel}
				</Eyebrow>
				<Heading
					as="p"
					size="md"
					weight="semibold"
					tone={!deprecated && apy != null ? "primary" : "default"}
					className="mt-1 tabular-nums"
				>
					{apy != null ? `${apy.toFixed(2)}%` : "—"}
				</Heading>
			</div>

			{/* ── Secondary metrics ──────────────────── */}
			<div className="mt-4 flex items-center gap-6">
				<div>
					<Eyebrow as="p" size="sm">
						{tvlLabel}
					</Eyebrow>
					<Text
						as="p"
						size="sm"
						weight="medium"
						className="mt-0.5 tabular-nums"
					>
						{tvl}
					</Text>
				</div>
				<div>
					<Eyebrow as="p" size="sm">
						Network
					</Eyebrow>
					<span className="mt-0.5 flex items-center gap-1.5">
						<NetworkEthereum variant="branded" size={16} />
						<Text as="span" size="sm" weight="medium">
							{chain}
						</Text>
					</span>
				</div>
			</div>

			{/* ── Allocation bar ─────────────────────── */}
			{activeAllocs.length > 0 && (
				<div className="mt-5">
					{strategyLabel && (
						<Eyebrow as="p" size="sm" className="mb-1.5">
							{strategyLabel}
						</Eyebrow>
					)}
					<AllocationBar allocations={activeAllocs} />
				</div>
			)}
		</div>
	);
}

function TokenPair({
	sourceToken,
	targetToken,
	size = 28,
}: {
	sourceToken: VaultTokenType;
	targetToken: VaultTokenType;
	size?: number;
}) {
	const SourceIcon = vaultTokenIcons[sourceToken];
	const TargetIcon = vaultTokenIcons[targetToken];

	return (
		<div className="flex shrink-0 items-center">
			<span className="relative z-[1]">
				<SourceIcon variant="background" size={size} className="rounded-full" />
			</span>
			<span className="-ml-1.5 rounded-full ring-2 ring-card">
				<TargetIcon variant="background" size={size} className="rounded-full" />
			</span>
		</div>
	);
}

export {
	allocationColor,
	TokenPair,
	VaultCard,
	type VaultCardProps,
	type VaultCardAllocation,
	type VaultTokenType,
};
