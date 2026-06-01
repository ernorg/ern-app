import { Head, Link, usePage } from "@inertiajs/react";
import {
	ArrowLineDown,
	ChartLineUp,
	ShieldCheck,
	Wallet,
} from "@phosphor-icons/react";
import { type FormEvent, useCallback, useMemo, useState } from "react";
import {
	Badge,
	Button,
	Eyebrow,
	Heading,
	Input,
	InputGroup,
	InputGroupAddon,
	PageHeader,
	Text,
	VaultCard,
	type VaultTokenType,
} from "ui";
import type { Address } from "viem";
import { useReadContracts } from "wagmi";
import {
	type ContractInfo,
	providerAllocationDisplayLabel,
} from "@/hooks/use-portfolio-positions";
import Layout from "@/layouts/app-layout";
import type {
	VaultsHowItWorksTranslations,
	VaultsTranslations,
} from "@/lib/types";
import { apiFetch, formatUsdCompact } from "@/lib/utils";
import { ernAbi, ernVaultV2Abi } from "@/wagmi.generated";

const MOCK_DEPRECATED_TVL_BY_ASSET: Partial<Record<string, number>> = {
	USDC: 184_300,
	USDT: 127_900,
};

const ASSET_TOKEN_MAP: Record<string, VaultTokenType> = {
	USDC: "usdc",
	USDT: "usdt",
	wBTC: "wbtc",
};

interface ComingSoonContract {
	slug: string;
	name: string;
	underlying_asset: string;
	counterparty_asset: string;
	version: number;
	decimals: number;
	active: boolean;
	provider_allocations: Array<{
		provider: string;
		weight_bps: number;
		provider_label?: string | null;
		current_apy?: number | null;
	}>;
}

interface VaultsProps {
	contracts: ContractInfo[];
	comingSoonContracts: ComingSoonContract[];
	translations: VaultsTranslations;
	[key: string]: unknown;
}

function useOnChainTvl(contracts: ContractInfo[]) {
	const calls = contracts.map((c) => ({
		address: c.address as Address,
		abi: c.version === 1 ? ernAbi : ernVaultV2Abi,
		functionName: "totalAssets" as const,
	}));

	const { data } = useReadContracts({
		contracts: calls,
		query: { staleTime: 60_000 },
	});

	return useMemo(() => {
		const map = new Map<string, number>();
		if (!data) return map;
		for (let i = 0; i < contracts.length; i++) {
			const result = data[i];
			if (result?.status === "success") {
				const raw = result.result as unknown as bigint;
				map.set(
					contracts[i].address,
					Number(raw) / 10 ** contracts[i].decimals,
				);
			}
		}
		return map;
	}, [data, contracts]);
}

function buildVaultAllocations(contract: ContractInfo) {
	return contract.provider_allocations
		.filter((p) => p.weight_bps > 0)
		.map((p) => ({
			name: providerAllocationDisplayLabel(p),
			weight: p.weight_bps / 100,
		}));
}

function getVaultTvlUsd(
	contract: ContractInfo,
	tvlByAddress: Map<string, number>,
) {
	return (
		tvlByAddress.get(contract.address) ??
		(Number(contract.total_assets_usd) || 0)
	);
}

function sortLiveVaults(a: ContractInfo, b: ContractInfo) {
	if (b.version !== a.version) return b.version - a.version;
	return a.name.localeCompare(b.name);
}

function sortDeprecatedVaults(a: ContractInfo, b: ContractInfo) {
	if (a.underlying_asset !== b.underlying_asset) {
		return a.underlying_asset.localeCompare(b.underlying_asset);
	}
	if (b.version !== a.version) return b.version - a.version;
	return a.name.localeCompare(b.name);
}

function buildMockDeprecatedVaults(
	liveContracts: ContractInfo[],
): ContractInfo[] {
	return liveContracts.map((contract) => {
		const trimmedName = contract.name.replace(/V\d+$/i, "");
		const mockVersion = Math.max(contract.version - 1, 1);

		return {
			...contract,
			name:
				trimmedName === contract.name ? `${contract.name} Legacy` : trimmedName,
			slug: `${contract.slug}-deprecated-preview`,
			address: `${contract.address}-deprecated-preview`,
			version: mockVersion,
			active: false,
			deprecated: true,
			current_apy: null,
			apy_7_days: null,
			apy_30_days: null,
			apy_90_days: null,
			total_assets_usd:
				MOCK_DEPRECATED_TVL_BY_ASSET[contract.underlying_asset] ?? 96_400,
		};
	});
}

function VaultCardLink({
	contract,
	tvlUsd,
	translations,
	deprecated,
	compact,
}: {
	contract: ContractInfo;
	tvlUsd: number;
	translations: VaultsTranslations;
	deprecated?: boolean;
	compact?: boolean;
}) {
	const allocations = buildVaultAllocations(contract);

	return (
		<Link
			href={`/vaults/${contract.slug}?from=vaults`}
			className="block cursor-pointer"
		>
			<VaultCard
				name={contract.name}
				version={contract.version}
				sourceToken={ASSET_TOKEN_MAP[contract.underlying_asset] ?? "usdc"}
				sourceLabel={contract.underlying_asset}
				targetToken="wbtc"
				targetLabel="wBTC"
				apy={deprecated ? null : contract.current_apy}
				apyLabel={translations.page.apy}
				tvl={formatUsdCompact(tvlUsd)}
				tvlLabel={translations.page.tvl}
				chain="Ethereum"
				allocations={allocations}
				strategyLabel="Strategy"
				deprecated={deprecated}
				compact={compact}
				className="h-full"
			/>
		</Link>
	);
}

const HOW_IT_WORKS_STEPS = [
	{ icon: ArrowLineDown, key: "deposit" as const },
	{ icon: ChartLineUp, key: "earn_yield" as const },
	{ icon: ShieldCheck, key: "managed_allocation" as const },
	{ icon: Wallet, key: "withdraw" as const },
];

function HowItWorks({
	translations,
}: {
	translations: VaultsHowItWorksTranslations;
}) {
	return (
		<section>
			<Eyebrow as="p">{translations.title}</Eyebrow>
			<div className="mt-4 grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-4">
				{HOW_IT_WORKS_STEPS.map((step, i) => (
					<div
						key={step.key}
						className="flex flex-col justify-between gap-6 rounded-2xl bg-card p-6"
					>
						<div className="flex items-start justify-between">
							<span className="font-display text-[40px] font-light leading-none tracking-tight text-foreground/10">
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
		</section>
	);
}

const NOTIFIED_STORAGE_KEY = "ern:vault-interest:notified";

function getNotifiedMap(): Record<string, boolean> {
	try {
		const raw = localStorage.getItem(NOTIFIED_STORAGE_KEY);
		if (!raw) return {};
		const parsed: unknown = JSON.parse(raw);
		if (Array.isArray(parsed)) {
			const migrated: Record<string, boolean> = {};
			for (const s of parsed) {
				if (typeof s === "string") migrated[s] = true;
			}
			localStorage.setItem(NOTIFIED_STORAGE_KEY, JSON.stringify(migrated));
			return migrated;
		}
		const obj = parsed as Record<string, unknown>;
		if (obj && typeof obj === "object") {
			const migrated: Record<string, boolean> = {};
			for (const key of Object.keys(obj)) {
				migrated[key] = true;
			}
			if (JSON.stringify(migrated) !== JSON.stringify(obj)) {
				localStorage.setItem(NOTIFIED_STORAGE_KEY, JSON.stringify(migrated));
			}
			return migrated;
		}
		return {};
	} catch {
		return {};
	}
}

function persistNotifiedEmail(slug: string, _email: string) {
	const map = getNotifiedMap();
	map[slug] = true;
	localStorage.setItem(NOTIFIED_STORAGE_KEY, JSON.stringify(map));
}

function NotifyForm({ slug }: { slug: string }) {
	const [email, setEmail] = useState("");
	const [submitted, setSubmitted] = useState(() => slug in getNotifiedMap());
	const [loading, setLoading] = useState(false);
	const [error, setError] = useState<string | null>(null);

	const handleSubmit = useCallback(
		async (e: FormEvent) => {
			e.preventDefault();
			setError(null);
			setLoading(true);

			try {
				const res = await apiFetch("/api/vault_interests", {
					method: "POST",
					body: JSON.stringify({ email, contract_slug: slug }),
				});

				if (res.ok) {
					setSubmitted(true);
					persistNotifiedEmail(slug, email);
				} else {
					const data = (await res.json()) as { error?: string };
					setError(data.error ?? "Something went wrong");
				}
			} catch {
				setError("Something went wrong");
			} finally {
				setLoading(false);
			}
		},
		[email, slug],
	);

	if (submitted) {
		return (
			<Text size="sm" weight="medium">
				You're on the list — we'll notify you when this vault launches.
			</Text>
		);
	}

	return (
		<form onSubmit={handleSubmit}>
			<InputGroup>
				<Input
					type="email"
					placeholder="your@email.com"
					required
					value={email}
					onChange={(e) => setEmail(e.target.value)}
					disabled={loading}
				/>
				<InputGroupAddon align="inline-end">
					<Button
						type="submit"
						variant="solid"
						colorScheme="primary"
						size="sm"
						disabled={loading}
					>
						Notify me
					</Button>
				</InputGroupAddon>
			</InputGroup>
			{error && (
				<Text size="sm" className="mt-1.5 text-destructive">
					{error}
				</Text>
			)}
		</form>
	);
}

export default function Vaults() {
	const { contracts, comingSoonContracts, translations } =
		usePage<VaultsProps>().props;
	const tvlByAddress = useOnChainTvl(contracts);

	const { liveContracts, deprecatedVaults, showingDeprecatedPreview } =
		useMemo(() => {
			const live = [...contracts.filter((c) => c.active && !c.deprecated)].sort(
				sortLiveVaults,
			);
			const deprecatedContracts = [
				...contracts.filter((c) => c.deprecated),
			].sort(sortDeprecatedVaults);
			const preview =
				import.meta.env.DEV &&
				deprecatedContracts.length === 0 &&
				live.length > 0;
			const deprecated = preview
				? buildMockDeprecatedVaults(live)
				: deprecatedContracts;
			const liveByAsset = new Map(
				live.map((contract) => [contract.underlying_asset, contract] as const),
			);

			return {
				liveContracts: live,
				deprecatedVaults: deprecated.map((contract) => ({
					contract,
					preview,
					replacement: liveByAsset.get(contract.underlying_asset),
				})),
				showingDeprecatedPreview: preview,
			};
		}, [contracts]);

	return (
		<Layout translations={translations}>
			<Head title={translations.page.title} />

			<PageHeader
				title={translations.page.title}
				description={translations.page.subtitle}
			/>

			<section className="space-y-4">
				<div className="flex items-end justify-between">
					<Heading as="h2" size="base" weight="medium">
						Live vaults
					</Heading>
					<Text size="sm">
						{liveContracts.length}{" "}
						{liveContracts.length === 1 ? "vault" : "vaults"}
					</Text>
				</div>

				{liveContracts.length > 0 ? (
					<div className="grid grid-cols-[var(--grid-card)] gap-4">
						{liveContracts.map((contract) => (
							<VaultCardLink
								key={contract.slug}
								contract={contract}
								tvlUsd={getVaultTvlUsd(contract, tvlByAddress)}
								translations={translations}
							/>
						))}
					</div>
				) : (
					<div className="rounded-2xl bg-muted p-5 sm:p-6">
						<Text size="sm">No live vaults are available right now.</Text>
					</div>
				)}
			</section>

			{comingSoonContracts.length > 0 && (
				<section className="space-y-4">
					<Heading as="h2" size="base" weight="medium">
						Coming soon
					</Heading>
					<div className="grid grid-cols-[var(--grid-card)] gap-4">
						{comingSoonContracts.map((contract) => {
							const allocations = contract.provider_allocations
								.filter((p) => p.weight_bps > 0)
								.map((p) => ({
									name: providerAllocationDisplayLabel(p),
									weight: p.weight_bps / 100,
								}));

							return (
								<VaultCard
									key={contract.slug}
									name={contract.name}
									version={contract.version}
									sourceToken={
										ASSET_TOKEN_MAP[contract.underlying_asset] ?? "usdc"
									}
									sourceLabel={contract.underlying_asset}
									targetToken="wbtc"
									targetLabel="wBTC"
									apy={null}
									apyLabel=""
									tvl=""
									tvlLabel=""
									chain="Ethereum"
									allocations={allocations}
									strategyLabel={
										allocations.length > 0 ? "Strategy" : undefined
									}
									comingSoon
									comingSoonCta={<NotifyForm slug={contract.slug} />}
									className="h-full"
								/>
							);
						})}
					</div>
				</section>
			)}

			<HowItWorks translations={translations.page.how_it_works} />

			{deprecatedVaults.length > 0 && (
				<section className="space-y-3">
					<div className="flex items-end justify-between">
						<div className="flex items-center gap-2">
							<Heading as="h2" size="base" weight="medium">
								Deprecated vaults
							</Heading>
							{showingDeprecatedPreview && (
								<Badge variant="outline">Preview</Badge>
							)}
						</div>
						<Text size="sm">
							{deprecatedVaults.length}{" "}
							{deprecatedVaults.length === 1 ? "vault" : "vaults"}
						</Text>
					</div>

					<div className="space-y-2">
						{deprecatedVaults.map(({ contract }) => (
							<VaultCardLink
								key={contract.slug}
								contract={contract}
								tvlUsd={getVaultTvlUsd(contract, tvlByAddress)}
								translations={translations}
								deprecated
								compact
							/>
						))}
					</div>
				</section>
			)}
		</Layout>
	);
}
