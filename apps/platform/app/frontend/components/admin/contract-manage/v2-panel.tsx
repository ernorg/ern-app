"use client";

import { ArrowSquareOut, Wallet } from "@phosphor-icons/react";
import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import {
	Alert,
	AlertDescription,
	AlertTitle,
	Button,
	Card,
	CardContent,
	CardHeader,
	CardTitle,
	Tooltip,
	TooltipContent,
	TooltipTrigger,
} from "ui";
import { type Address, encodeFunctionData } from "viem";
import {
	useAccount,
	useChainId,
	useChains,
	usePublicClient,
	useReadContract,
	useReadContracts,
	useWalletClient,
	useWriteContract,
} from "wagmi";
import { AllocationInput } from "@/components/admin/contract-manage/allocation-input";
import { ContractReadCard } from "@/components/admin/contract-manage/contract-read-card";
import {
	ContractWriteForm,
	TransactionFlowErrorBanner,
} from "@/components/admin/contract-manage/contract-write-form";
import { ProviderStatusBadge } from "@/components/admin/contract-manage/provider-status-badge";
import { ConnectButton } from "@/components/connect-button";
import { getExplorerBaseUrl, getExplorerTxUrl } from "@/lib/explorer-urls";
import { useNetworkCheck } from "@/onchain/hooks/use-network-check";
import { useTransactionFlow } from "@/onchain/hooks/use-transaction-flow";
import type { ManageContract } from "@/pages/admin/contract-manage";
import { ernVaultV2Abi, providerAbi } from "@/wagmi.generated";

const PROVIDER_STATUS_EXITED = 2;
const ANVIL_CHAIN_ID = 31337;

function formatUsd(value: unknown, decimals: number): string {
	if (value == null || value === undefined) return "-";
	try {
		const num = BigInt(value as string | number | bigint);
		const formatted = Number(num) / 10 ** decimals;
		return (
			"$" +
			formatted.toLocaleString(undefined, {
				minimumFractionDigits: 2,
				maximumFractionDigits: 2,
			})
		);
	} catch {
		return String(value);
	}
}

function formatBps(value: unknown): string {
	if (value == null || value === undefined) return "-";
	try {
		const bps = Number(BigInt(value as string | number | bigint));
		const pct = (bps / 100).toFixed(2);
		return `${bps} bps (${pct}%)`;
	} catch {
		return String(value);
	}
}

function formatShares(value: unknown, decimals: number): string {
	if (value == null || value === undefined) return "-";
	try {
		const num = BigInt(value as string | number | bigint);
		return (Number(num) / 10 ** decimals).toLocaleString(undefined, {
			minimumFractionDigits: 2,
			maximumFractionDigits: 6,
		});
	} catch {
		return String(value);
	}
}

function formatTimestamp(value: unknown): string {
	if (value == null || value === undefined) return "-";
	try {
		const ts = Number(BigInt(value as string | number | bigint));
		if (ts === 0) return "-";
		return new Date(ts * 1000).toLocaleString();
	} catch {
		return String(value);
	}
}

function formatRaw(value: unknown): string {
	if (value == null || value === undefined) return "-";
	return String(value);
}

function formatAddress(value: unknown): string {
	if (value == null || value === undefined) return "-";
	const addr = String(value);
	return `${addr.slice(0, 6)}...${addr.slice(-4)}`;
}

function currentPlaceholder(value: unknown, example: string): string {
	if (value == null) return `null (ex: ${example})`;
	return String(value);
}

interface V2PanelProps {
	contract: ManageContract;
	walletConnected: boolean;
	assetManagers: string[];
}

export function V2Panel({
	contract,
	walletConnected,
	assetManagers,
}: V2PanelProps) {
	const vaultAddress = contract.address as Address;
	const decimals = contract.decimals;
	const chainId = useChainId();
	const explorerBase = getExplorerBaseUrl(chainId);
	const { address: walletAddress } = useAccount();
	const { isWrongNetwork, expectedChainName } = useNetworkCheck();
	const chains = useChains();
	const currentChain = chains.find((c) => c.id === chainId);

	const { writeContractAsync } = useWriteContract();
	const { data: walletClient } = useWalletClient();
	const publicClient = usePublicClient();
	const { data: decimalsData } = useReadContract({
		address: vaultAddress,
		abi: ernVaultV2Abi,
		functionName: "decimals",
	});
	const underlyingDecimals = decimals;
	const shareDecimals = decimalsData ?? decimals;

	const { data: providersData, refetch: refetchProviders } = useReadContract({
		address: vaultAddress,
		abi: ernVaultV2Abi,
		functionName: "getProviders",
	});
	const providers = ((providersData as Address[] | undefined) ??
		[]) as Address[];

	const { data: routersData, refetch: refetchRouters } = useReadContract({
		address: vaultAddress,
		abi: ernVaultV2Abi,
		functionName: "getApprovedRouters",
	});
	const routers = ((routersData as Address[] | undefined) ?? []) as Address[];

	const { data: protocolFeeBpsData, refetch: refetchProtocolFeeBps } =
		useReadContract({
			address: vaultAddress,
			abi: ernVaultV2Abi,
			functionName: "protocolFeeBps",
		});
	const { data: feeRecipientData, refetch: refetchFeeRecipient } =
		useReadContract({
			address: vaultAddress,
			abi: ernVaultV2Abi,
			functionName: "feeRecipient",
		});
	const { data: rewardDurationData, refetch: refetchRewardDuration } =
		useReadContract({
			address: vaultAddress,
			abi: ernVaultV2Abi,
			functionName: "rewardDuration",
		});
	const { data: maxAllocationData, refetch: refetchMaxAllocation } =
		useReadContract({
			address: vaultAddress,
			abi: ernVaultV2Abi,
			functionName: "maxAllocationPerProvider",
		});
	const { data: rebalanceCooldownData, refetch: refetchRebalanceCooldown } =
		useReadContract({
			address: vaultAddress,
			abi: ernVaultV2Abi,
			functionName: "rebalanceCooldown",
		});
	const { data: allocationMarginData, refetch: refetchAllocationMargin } =
		useReadContract({
			address: vaultAddress,
			abi: ernVaultV2Abi,
			functionName: "allocationMargin",
		});

	const { data: assetManagerRoleHash } = useReadContract({
		address: vaultAddress,
		abi: ernVaultV2Abi,
		functionName: "ASSET_MANAGER_ROLE",
	});

	const { data: connectedHasAssetManager, refetch: refetchHasAssetManager } =
		useReadContract({
			address: vaultAddress,
			abi: ernVaultV2Abi,
			functionName: "hasRole",
			args:
				walletAddress && assetManagerRoleHash != null
					? [assetManagerRoleHash, walletAddress]
					: undefined,
			query: {
				enabled: Boolean(walletAddress && assetManagerRoleHash != null),
			},
		});

	const [resolvedAssetManagers, setResolvedAssetManagers] = useState(() => {
		const set = new Set(assetManagers.map((a) => a.toLowerCase()));
		if (connectedHasAssetManager && walletAddress) {
			set.add(walletAddress.toLowerCase());
		}
		return Array.from(set);
	});

	useEffect(() => {
		const set = new Set(assetManagers.map((a) => a.toLowerCase()));
		if (connectedHasAssetManager && walletAddress) {
			set.add(walletAddress.toLowerCase());
		}
		if (connectedHasAssetManager === false && walletAddress) {
			set.delete(walletAddress.toLowerCase());
		}
		setResolvedAssetManagers(Array.from(set));
	}, [assetManagers, connectedHasAssetManager, walletAddress]);

	const statusContracts = useMemo(
		() =>
			providers.map((provider) => ({
				address: vaultAddress,
				abi: ernVaultV2Abi,
				functionName: "providerStatus" as const,
				args: [provider] as const,
			})),
		[vaultAddress, providers],
	);

	const providerDataContracts = useMemo(
		() =>
			providers.flatMap((provider) => [
				{
					address: provider,
					abi: providerAbi,
					functionName: "totalAssets" as const,
				},
				{
					address: provider,
					abi: providerAbi,
					functionName: "totalDeposited" as const,
				},
				{
					address: provider,
					abi: providerAbi,
					functionName: "name" as const,
				},
			]),
		[providers],
	);

	const targetAllocationContracts = useMemo(
		() =>
			providers.map((provider) => ({
				address: vaultAddress,
				abi: ernVaultV2Abi,
				functionName: "targetAllocation" as const,
				args: [provider] as const,
			})),
		[vaultAddress, providers],
	);

	const { data: statusResults, refetch: refetchStatuses } = useReadContracts({
		contracts: statusContracts,
	});

	const { data: providerDataResults, refetch: refetchProviderData } =
		useReadContracts({
			contracts: providerDataContracts,
		});

	const { data: targetAllocationResults, refetch: refetchTargetAllocations } =
		useReadContracts({
			contracts: targetAllocationContracts,
		});

	const providerRows = useMemo(() => {
		if (
			!statusResults ||
			!providerDataResults ||
			statusResults.length !== providers.length ||
			providerDataResults.length !== providers.length * 3
		)
			return [];
		const rows: Array<{
			address: Address;
			name: string | null;
			status: number;
			totalAssets: bigint;
			totalDeposited: bigint;
			yield: bigint;
		}> = [];
		for (let i = 0; i < providers.length; i++) {
			const statusResult = statusResults[i];
			const assetsResult = providerDataResults[i * 3];
			const depositedResult = providerDataResults[i * 3 + 1];
			const nameResult = providerDataResults[i * 3 + 2];
			const status =
				statusResult?.status === "success" ? Number(statusResult.result) : 0;
			const totalAssets =
				assetsResult?.status === "success"
					? BigInt(assetsResult.result as string | number | bigint)
					: 0n;
			const totalDeposited =
				depositedResult?.status === "success"
					? BigInt(depositedResult.result as string | number | bigint)
					: 0n;
			const name =
				nameResult?.status === "success" ? (nameResult.result as string) : null;
			rows.push({
				address: providers[i],
				name,
				status,
				totalAssets,
				totalDeposited,
				yield: totalAssets - totalDeposited,
			});
		}
		return rows;
	}, [statusResults, providerDataResults, providers]);

	const targetAllocationPlaceholders = useMemo(() => {
		if (
			!targetAllocationResults ||
			targetAllocationResults.length !== providers.length
		)
			return providers.map(() => "2500");
		return providers.map((_, i) => {
			const r = targetAllocationResults[i];
			if (r?.status !== "success") return "2500";
			return String(r.result as bigint);
		});
	}, [targetAllocationResults, providers]);

	const pendingRoleGrantRef = useRef<string | null>(null);
	const pendingRoleRevokeRef = useRef<string | null>(null);

	const addAssetManager = useCallback((address: string) => {
		setResolvedAssetManagers((prev) => {
			const lower = address.toLowerCase();
			if (prev.includes(lower)) return prev;
			return [...prev, lower];
		});
	}, []);

	const removeAssetManager = useCallback((address: string) => {
		setResolvedAssetManagers((prev) => {
			const lower = address.toLowerCase();
			const next = prev.filter((a) => a !== lower);
			return next.length === prev.length ? prev : next;
		});
	}, []);

	const refetchAll = useCallback(() => {
		refetchProviders();
		refetchRouters();
		refetchProtocolFeeBps();
		refetchFeeRecipient();
		refetchRewardDuration();
		refetchMaxAllocation();
		refetchRebalanceCooldown();
		refetchAllocationMargin();
		refetchStatuses();
		refetchProviderData();
		refetchTargetAllocations();
		refetchHasAssetManager();
	}, [
		refetchProviders,
		refetchRouters,
		refetchProtocolFeeBps,
		refetchFeeRecipient,
		refetchRewardDuration,
		refetchMaxAllocation,
		refetchRebalanceCooldown,
		refetchAllocationMargin,
		refetchStatuses,
		refetchProviderData,
		refetchTargetAllocations,
		refetchHasAssetManager,
	]);

	return (
		<div className="space-y-8">
			{/* Read-only: Vault State */}
			<section>
				<h3 className="mb-4 text-lg font-semibold">Vault State</h3>
				<div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4">
					<ContractReadCard
						label="totalAssets"
						address={vaultAddress}
						abi={ernVaultV2Abi}
						functionName="totalAssets"
						formatValue={(v) => formatUsd(v, underlyingDecimals)}
						tooltip="Total value of underlying assets held across all providers"
					/>
					<ContractReadCard
						label="totalSupply"
						address={vaultAddress}
						abi={ernVaultV2Abi}
						functionName="totalSupply"
						formatValue={(v) => formatShares(v, shareDecimals)}
						tooltip="Total vault shares currently in circulation"
					/>
					<ContractReadCard
						label="protocolFeeBps"
						address={vaultAddress}
						abi={ernVaultV2Abi}
						functionName="protocolFeeBps"
						formatValue={formatBps}
						tooltip="Protocol fee taken on yield, in basis points (1 bps = 0.01%)"
					/>
					<ContractReadCard
						label="feeRecipient"
						address={vaultAddress}
						abi={ernVaultV2Abi}
						functionName="feeRecipient"
						formatValue={formatAddress}
						tooltip="Address that receives collected protocol fees"
					/>
					<ContractReadCard
						label="rewardDuration"
						address={vaultAddress}
						abi={ernVaultV2Abi}
						functionName="rewardDuration"
						formatValue={formatRaw}
						tooltip="Time window (seconds) over which harvested rewards are streamed to depositors"
					/>
					<ContractReadCard
						label="rewardRate"
						address={vaultAddress}
						abi={ernVaultV2Abi}
						functionName="rewardRate"
						formatValue={formatRaw}
						tooltip="Reward tokens distributed per second during the current reward period"
					/>
					<ContractReadCard
						label="periodFinish"
						address={vaultAddress}
						abi={ernVaultV2Abi}
						functionName="periodFinish"
						formatValue={formatTimestamp}
						tooltip="Timestamp when the current reward distribution period ends"
					/>
					<ContractReadCard
						label="rewardPerToken"
						address={vaultAddress}
						abi={ernVaultV2Abi}
						functionName="rewardPerToken"
						formatValue={formatRaw}
						tooltip="Accumulated reward per share, used to calculate individual earnings"
					/>
					<ContractReadCard
						label="allocationMargin"
						address={vaultAddress}
						abi={ernVaultV2Abi}
						functionName="allocationMargin"
						formatValue={formatRaw}
						tooltip="Allowed deviation (bps) from target allocations before a rebalance is needed"
					/>
					<ContractReadCard
						label="maxAllocationPerProvider"
						address={vaultAddress}
						abi={ernVaultV2Abi}
						functionName="maxAllocationPerProvider"
						formatValue={formatRaw}
						tooltip="Maximum share of total assets (bps) that can be allocated to a single provider"
					/>
					<ContractReadCard
						label="rebalanceCooldown"
						address={vaultAddress}
						abi={ernVaultV2Abi}
						functionName="rebalanceCooldown"
						formatValue={formatRaw}
						tooltip="Minimum time (seconds) that must pass between rebalance operations"
					/>
					<ContractReadCard
						label="lastRebalanceTimestamp"
						address={vaultAddress}
						abi={ernVaultV2Abi}
						functionName="lastRebalanceTimestamp"
						formatValue={formatTimestamp}
						tooltip="Timestamp of the most recent rebalance"
					/>
				</div>
			</section>

			{/* Read-only: Providers */}
			<section>
				<h3 className="mb-4 text-lg font-semibold">Providers</h3>
				{providerRows.length === 0 ? (
					<p className="text-muted-foreground text-sm">No providers</p>
				) : (
					<div className="overflow-x-auto rounded-lg border">
						<table className="w-full text-sm">
							<thead>
								<tr className="border-b bg-muted/50">
									<th className="px-4 py-2 text-left font-medium">Name</th>
									<th className="px-4 py-2 text-left font-medium">Address</th>
									<th className="px-4 py-2 text-left font-medium">Status</th>
									<th className="px-4 py-2 text-right font-medium">
										<Tooltip>
											<TooltipTrigger
												render={
													<span className="cursor-help underline decoration-dotted underline-offset-4" />
												}
											>
												Assets
											</TooltipTrigger>
											<TooltipContent>
												Current total value held by the provider, including any
												accrued yield
											</TooltipContent>
										</Tooltip>
									</th>
									<th className="px-4 py-2 text-right font-medium">
										<Tooltip>
											<TooltipTrigger
												render={
													<span className="cursor-help underline decoration-dotted underline-offset-4" />
												}
											>
												Deposited
											</TooltipTrigger>
											<TooltipContent>
												Original amount deposited into the provider (principal
												only, no yield)
											</TooltipContent>
										</Tooltip>
									</th>
									<th className="px-4 py-2 text-right font-medium">
										<Tooltip>
											<TooltipTrigger
												render={
													<span className="cursor-help underline decoration-dotted underline-offset-4" />
												}
											>
												Yield
											</TooltipTrigger>
											<TooltipContent>
												Unrealized yield: Assets minus Deposited (profit
												generated by the provider)
											</TooltipContent>
										</Tooltip>
									</th>
								</tr>
							</thead>
							<tbody>
								{providerRows.map((row) => (
									<tr key={row.address} className="border-b last:border-b-0">
										<td className="px-4 py-2 text-sm font-medium">
											{row.name ?? (
												<span className="text-muted-foreground">—</span>
											)}
										</td>
										<td className="px-4 py-2 font-mono text-xs">
											{explorerBase ? (
												<a
													href={`${explorerBase}/address/${row.address}`}
													target="_blank"
													rel="noopener noreferrer"
													className="inline-flex items-center gap-1 hover:underline"
												>
													{row.address}
													<ArrowSquareOut className="size-3 shrink-0 text-muted-foreground" />
												</a>
											) : (
												row.address
											)}
										</td>
										<td className="px-4 py-2">
											<ProviderStatusBadge status={row.status} />
										</td>
										<td className="px-4 py-2 text-right font-mono tabular-nums">
											{formatUsd(row.totalAssets, underlyingDecimals)}
										</td>
										<td className="px-4 py-2 text-right font-mono tabular-nums">
											{formatUsd(row.totalDeposited, underlyingDecimals)}
										</td>
										<td className="px-4 py-2 text-right font-mono tabular-nums text-success">
											{formatUsd(row.yield, underlyingDecimals)}
										</td>
									</tr>
								))}
							</tbody>
						</table>
					</div>
				)}
			</section>

			{/* Read-only: Routers */}
			<section>
				<h3 className="mb-4 text-lg font-semibold">Approved Routers</h3>
				{routers.length === 0 ? (
					<p className="text-muted-foreground text-sm">No routers</p>
				) : (
					<div className="overflow-x-auto rounded-lg border">
						<table className="w-full text-sm">
							<thead>
								<tr className="border-b bg-muted/50">
									<th className="px-4 py-2 text-left font-medium">#</th>
									<th className="px-4 py-2 text-left font-medium">Address</th>
								</tr>
							</thead>
							<tbody>
								{routers.map((r, i) => (
									<tr key={r} className="border-b last:border-b-0">
										<td className="px-4 py-2 text-muted-foreground">{i + 1}</td>
										<td className="px-4 py-2 font-mono text-xs">
											{explorerBase ? (
												<a
													href={`${explorerBase}/address/${r}`}
													target="_blank"
													rel="noopener noreferrer"
													className="inline-flex items-center gap-1 hover:underline"
												>
													{r}
													<ArrowSquareOut className="size-3 shrink-0 text-muted-foreground" />
												</a>
											) : (
												r
											)}
										</td>
									</tr>
								))}
							</tbody>
						</table>
					</div>
				)}
			</section>

			{/* Read-only: Asset Managers */}
			<section>
				<h3 className="mb-4 text-lg font-semibold">Asset Managers</h3>
				{resolvedAssetManagers.length === 0 ? (
					<p className="text-muted-foreground text-sm">
						No addresses have ASSET_MANAGER_ROLE
					</p>
				) : (
					<div className="overflow-x-auto rounded-lg border">
						<table className="w-full text-sm">
							<thead>
								<tr className="border-b bg-muted/50">
									<th className="px-4 py-2 text-left font-medium">#</th>
									<th className="px-4 py-2 text-left font-medium">Address</th>
								</tr>
							</thead>
							<tbody>
								{resolvedAssetManagers.map((addr, i) => (
									<tr key={addr} className="border-b last:border-b-0">
										<td className="px-4 py-2 text-muted-foreground">{i + 1}</td>
										<td className="px-4 py-2 font-mono text-xs">
											{explorerBase ? (
												<a
													href={`${explorerBase}/address/${addr}`}
													target="_blank"
													rel="noopener noreferrer"
													className="inline-flex items-center gap-1 hover:underline"
												>
													{addr}
													<ArrowSquareOut className="size-3 shrink-0 text-muted-foreground" />
												</a>
											) : (
												addr
											)}
										</td>
									</tr>
								))}
							</tbody>
						</table>
					</div>
				)}
			</section>

			{!walletConnected ? (
				<Alert variant="warning">
					<Wallet className="size-4" />
					<AlertTitle>Wallet not connected</AlertTitle>
					<AlertDescription className="mt-2 space-y-3">
						<p>
							A connected wallet is required to sign admin transactions on this
							contract.
						</p>
						<ConnectButton label="Connect Wallet" />
					</AlertDescription>
				</Alert>
			) : (
				<>
					<Alert variant={isWrongNetwork ? "error" : "info"}>
						<Wallet className="size-4" />
						<AlertTitle>
							{isWrongNetwork ? "Wrong network" : "Wallet connected"}
						</AlertTitle>
						<AlertDescription>
							<span className="font-mono text-xs">{walletAddress}</span>
							{" on "}
							<span className="font-medium">
								{currentChain?.name ?? `Chain ${chainId}`}
							</span>
							{isWrongNetwork && (
								<span>
									{" "}
									— please switch to{" "}
									<span className="font-medium">{expectedChainName}</span>
								</span>
							)}
						</AlertDescription>
					</Alert>

					{/* Write: Fee Management */}
					<section>
						<h3 className="mb-4 text-lg font-semibold">Fee Management</h3>
						<div className="grid gap-4 sm:grid-cols-2">
							<ContractWriteForm
								title="setProtocolFeeBps"
								description="Sends a zero-yield harvest for all providers then sets the fee. Both must land in the same block."
								fields={[
									{
										name: "feeBps",
										label: "Fee (bps)",
										type: "number",
										placeholder: currentPlaceholder(protocolFeeBpsData, "200"),
									},
								]}
								onSubmit={async (values) => {
									if (!walletClient?.account || !publicClient) {
										throw new Error("Wallet not connected");
									}
									if (routers.length === 0) {
										throw new Error("No approved routers — add a router first");
									}

									const account = walletClient.account;

									if (
										!statusResults ||
										statusResults.length !== providers.length ||
										statusResults.some((r) => r?.status !== "success")
									) {
										throw new Error(
											"Provider statuses not fully loaded — cannot safely harvest all providers before changing the fee",
										);
									}

									const nonExitedProviders = providers.filter(
										(_, i) =>
											Number(statusResults[i].result) !==
											PROVIDER_STATUS_EXITED,
									);

									const harvestCalldata = encodeFunctionData({
										abi: ernVaultV2Abi,
										functionName: "harvest",
										args: [nonExitedProviders, 1n, routers[0], "0x"],
									});

									const setFeeCalldata = encodeFunctionData({
										abi: ernVaultV2Abi,
										functionName: "setProtocolFeeBps",
										args: [Number(values.feeBps || "0")],
									});

									const isAnvil = chainId === ANVIL_CHAIN_ID;

									if (isAnvil) {
										// On Anvil: snapshot → pause automine → send both txs → mine → restore.
										// On failure, revert snapshot to drop queued txs before restoring automine.
										const transport = publicClient.transport;
										const rpc = (method: string, params?: unknown[]) =>
											transport.request({ method, params });

										const snapshotId = (await rpc("evm_snapshot")) as string;
										let success = false;
										await rpc("evm_setAutomine", [false]);
										try {
											const harvestHash = await walletClient.sendTransaction({
												to: vaultAddress,
												data: harvestCalldata,
												chain: walletClient.chain,
												account,
											});

											const setFeeHash = await walletClient.sendTransaction({
												to: vaultAddress,
												data: setFeeCalldata,
												chain: walletClient.chain,
												account,
											});

											await rpc("evm_mine");
											success = true;
											return [harvestHash, setFeeHash];
										} finally {
											if (!success) {
												try {
													await rpc("evm_revert", [snapshotId]);
												} catch (e) {
													console.warn("evm_revert failed:", e);
												}
											}
											await rpc("evm_setAutomine", [true]);
										}
									}

									// Mainnet / other chains: use wallet_sendCalls (EIP-5792)
									// to request atomic batching from the wallet.
									let batchId: string;
									try {
										batchId = (await walletClient.request({
											method: "wallet_sendCalls" as string,
											params: [
												{
													version: "1.0",
													from: account.address,
													chainId: `0x${chainId.toString(16)}`,
													atomicRequired: true,
													calls: [
														{
															to: vaultAddress,
															data: harvestCalldata,
															value: "0x0",
														},
														{
															to: vaultAddress,
															data: setFeeCalldata,
															value: "0x0",
														},
													],
												},
											],
										} as never)) as string;
									} catch (err: unknown) {
										const code = (err as { code?: number }).code;
										if (code === 5760) {
											throw new Error(
												"Wallet does not support atomic batching (EIP-5792 code 5760). Use a wallet that supports atomic execution (e.g. a smart account).",
											);
										}
										throw err;
									}

									// Poll wallet_getCallsStatus until the batch settles and
									// receipts with real transaction hashes are available.
									const POLL_INTERVAL_MS = 2_000;
									const POLL_TIMEOUT_MS = 120_000;
									const start = Date.now();

									while (Date.now() - start < POLL_TIMEOUT_MS) {
										const status = (await walletClient.request({
											method: "wallet_getCallsStatus" as string,
											params: [batchId],
										} as never)) as {
											status: number;
											receipts?: Array<{
												transactionHash: `0x${string}`;
											}>;
										};

										// EIP-5792 status codes: 100 = PENDING, 200 = CONFIRMED,
										// 400+ = failure (FAILED / REVERTED / etc.)
										if (status.status === 200 && status.receipts?.length) {
											return status.receipts.map((r) => r.transactionHash) as [
												`0x${string}`,
												...`0x${string}`[],
											];
										}

										if (status.status >= 400) {
											throw new Error(
												`Batch ${batchId} failed with status ${status.status}`,
											);
										}

										await new Promise((resolve) =>
											setTimeout(resolve, POLL_INTERVAL_MS),
										);
									}

									throw new Error(
										"Timed out waiting for batched transaction receipts",
									);
								}}
								submitLabel="Harvest + Set Fee"
								onSuccess={refetchAll}
							/>
							<ContractWriteForm
								title="setFeeRecipient"
								description="Update the address that receives collected protocol fees."
								fields={[
									{
										name: "recipient",
										label: "Recipient address",
										placeholder: currentPlaceholder(
											feeRecipientData,
											"0xAbCdEf0123456789aBCdEf0123456789abCDef01",
										),
									},
								]}
								onSubmit={async (values) => {
									const hash = await writeContractAsync({
										address: vaultAddress,
										abi: ernVaultV2Abi,
										functionName: "setFeeRecipient",
										args: [values.recipient as Address],
									});
									return hash;
								}}
								submitLabel="Set Recipient"
								onSuccess={refetchAll}
							/>
						</div>
					</section>

					{/* Write: Reward Config */}
					<section>
						<h3 className="mb-4 text-lg font-semibold">Reward Config</h3>
						<ContractWriteForm
							title="setRewardDuration"
							description="Set the time window over which harvested rewards are streamed to depositors. Takes effect on the next harvest."
							fields={[
								{
									name: "duration",
									label: "Duration (seconds)",
									type: "number",
									placeholder: currentPlaceholder(rewardDurationData, "604800"),
								},
							]}
							onSubmit={async (values) => {
								const hash = await writeContractAsync({
									address: vaultAddress,
									abi: ernVaultV2Abi,
									functionName: "setRewardDuration",
									args: [BigInt(values.duration || "0")],
								});
								return hash;
							}}
							submitLabel="Set Duration"
							onSuccess={refetchAll}
						/>
					</section>

					{/* Write: Guardrails */}
					<section>
						<h3 className="mb-4 text-lg font-semibold">Guardrails</h3>
						<div className="grid gap-4 sm:grid-cols-3">
							<ContractWriteForm
								title="setMaxAllocationPerProvider"
								description="Cap how much of total assets any single provider can hold. Set to 0 to disable."
								fields={[
									{
										name: "maxBps",
										label: "Max bps per provider",
										type: "number",
										placeholder: currentPlaceholder(maxAllocationData, "3500"),
									},
								]}
								onSubmit={async (values) => {
									const hash = await writeContractAsync({
										address: vaultAddress,
										abi: ernVaultV2Abi,
										functionName: "setMaxAllocationPerProvider",
										args: [Number(values.maxBps || "0")],
									});
									return hash;
								}}
								submitLabel="Set Max"
								onSuccess={refetchAll}
							/>
							<ContractWriteForm
								title="setRebalanceCooldown"
								description="Minimum time between consecutive rebalance operations. Must be between 24 hours and 30 days once set."
								fields={[
									{
										name: "cooldown",
										label: "Cooldown (seconds)",
										type: "number",
										placeholder: currentPlaceholder(
											rebalanceCooldownData,
											"3600",
										),
									},
								]}
								onSubmit={async (values) => {
									const hash = await writeContractAsync({
										address: vaultAddress,
										abi: ernVaultV2Abi,
										functionName: "setRebalanceCooldown",
										args: [BigInt(values.cooldown || "0")],
									});
									return hash;
								}}
								submitLabel="Set Cooldown"
								onSuccess={refetchAll}
							/>
							<ContractWriteForm
								title="setAllocationMargin"
								description="Allowed deviation from target allocations for custom-ratio deposits/withdrawals."
								fields={[
									{
										name: "marginBps",
										label: "Margin (bps)",
										type: "number",
										placeholder: currentPlaceholder(
											allocationMarginData,
											"150",
										),
									},
								]}
								onSubmit={async (values) => {
									const hash = await writeContractAsync({
										address: vaultAddress,
										abi: ernVaultV2Abi,
										functionName: "setAllocationMargin",
										args: [Number(values.marginBps || "0")],
									});
									return hash;
								}}
								submitLabel="Set Margin"
								onSuccess={refetchAll}
							/>
						</div>
					</section>

					{/* Write: Router Management */}
					<section>
						<h3 className="mb-4 text-lg font-semibold">Router Management</h3>
						<div className="grid gap-4 sm:grid-cols-2">
							<ContractWriteForm
								title="approveRouter"
								description="Whitelist a swap router for use during harvest. Requires GOVERNANCE_ROLE (timelocked)."
								fields={[
									{
										name: "router",
										label: "Router address",
										placeholder: "0x111111125421cA6dc452d289314280a0f8842A65",
									},
								]}
								onSubmit={async (values) => {
									const hash = await writeContractAsync({
										address: vaultAddress,
										abi: ernVaultV2Abi,
										functionName: "approveRouter",
										args: [values.router as Address],
									});
									return hash;
								}}
								submitLabel="Approve"
								onSuccess={refetchAll}
							/>
							<ContractWriteForm
								title="revokeRouter"
								description="Remove a swap router from the whitelist. Instant (no timelock) for emergency response."
								fields={[
									{
										name: "router",
										label: "Router address",
										placeholder: "0x111111125421cA6dc452d289314280a0f8842A65",
									},
								]}
								onSubmit={async (values) => {
									const hash = await writeContractAsync({
										address: vaultAddress,
										abi: ernVaultV2Abi,
										functionName: "revokeRouter",
										args: [values.router as Address],
									});
									return hash;
								}}
								submitLabel="Revoke"
								onSuccess={refetchAll}
							/>
						</div>
					</section>

					{/* Write: Asset Management */}
					<section>
						<h3 className="mb-4 text-lg font-semibold">Asset Management</h3>
						<p className="text-muted-foreground mb-4 text-sm">
							<code className="font-mono text-xs">setRebalanceTargets</code>,{" "}
							<code className="font-mono text-xs">rebalance</code>, and{" "}
							<code className="font-mono text-xs">moveFunds</code> require{" "}
							<code className="font-mono text-xs">ASSET_MANAGER_ROLE</code>. The
							vault default admin can grant or revoke it here.
						</p>
						{walletAddress && (
							<p className="mb-4 text-sm">
								<span className="text-muted-foreground">
									Connected wallet has ASSET_MANAGER_ROLE:{" "}
								</span>
								<span className="font-medium">
									{connectedHasAssetManager === undefined
										? "…"
										: connectedHasAssetManager
											? "yes"
											: "no"}
								</span>
							</p>
						)}
						{assetManagerRoleHash != null ? (
							<div className="mb-6 grid gap-4 sm:grid-cols-2">
								<ContractWriteForm
									title="grantRole — ASSET_MANAGER_ROLE"
									description="Grant the ASSET_MANAGER_ROLE to an address, allowing it to set targets, rebalance, and move funds."
									fields={[
										{
											name: "account",
											label: "Account address",
											placeholder:
												walletAddress ??
												"0xAbCdEf0123456789aBCdEf0123456789abCDef01",
										},
									]}
									onSubmit={async (values) => {
										pendingRoleGrantRef.current = values.account;
										const hash = await writeContractAsync({
											address: vaultAddress,
											abi: ernVaultV2Abi,
											functionName: "grantRole",
											args: [assetManagerRoleHash, values.account as Address],
										});
										return hash;
									}}
									submitLabel="Grant role"
									onSuccess={() => {
										if (pendingRoleGrantRef.current) {
											addAssetManager(pendingRoleGrantRef.current);
											pendingRoleGrantRef.current = null;
										}
										refetchAll();
									}}
								/>
								<ContractWriteForm
									title="revokeRole — ASSET_MANAGER_ROLE"
									description="Remove the ASSET_MANAGER_ROLE from an address, revoking its ability to manage vault allocations."
									fields={[
										{
											name: "account",
											label: "Account address",
											placeholder:
												walletAddress ??
												"0xAbCdEf0123456789aBCdEf0123456789abCDef01",
										},
									]}
									onSubmit={async (values) => {
										pendingRoleRevokeRef.current = values.account;
										const hash = await writeContractAsync({
											address: vaultAddress,
											abi: ernVaultV2Abi,
											functionName: "revokeRole",
											args: [assetManagerRoleHash, values.account as Address],
										});
										return hash;
									}}
									submitLabel="Revoke role"
									onSuccess={() => {
										if (pendingRoleRevokeRef.current) {
											removeAssetManager(pendingRoleRevokeRef.current);
											pendingRoleRevokeRef.current = null;
										}
										refetchAll();
									}}
								/>
							</div>
						) : (
							<p className="text-muted-foreground mb-6 text-sm">
								Loading role id…
							</p>
						)}
						{providers.length > 0 && (
							<div className="grid gap-6 sm:grid-cols-3">
								<SetRebalanceTargetsForm
									vaultAddress={vaultAddress}
									providers={providers.map(String)}
									allocationPlaceholders={targetAllocationPlaceholders}
									abi={ernVaultV2Abi}
									writeContractAsync={writeContractAsync}
									onSuccess={refetchAll}
								/>
								<RebalanceForm
									vaultAddress={vaultAddress}
									providers={providers.map(String)}
									allocationPlaceholders={targetAllocationPlaceholders}
									abi={ernVaultV2Abi}
									writeContractAsync={writeContractAsync}
									onSuccess={refetchAll}
								/>
								<MoveFundsForm
									vaultAddress={vaultAddress}
									abi={ernVaultV2Abi}
									writeContractAsync={writeContractAsync}
									onSuccess={refetchAll}
									fromIndexPlaceholder="0"
									toIndexPlaceholder={providers.length > 1 ? "1" : "0"}
									amountPlaceholder={
										providerRows[0]?.totalDeposited !== undefined
											? providerRows[0].totalDeposited.toString()
											: "2500000000000000000"
									}
								/>
							</div>
						)}
					</section>

					{/* Write: Provider Emergency */}
					{providers.length > 0 && (
						<section>
							<h3 className="mb-4 text-lg font-semibold">Provider Emergency</h3>
							<div className="space-y-3">
								{providers.map((provider) => {
									const row = providerRows.find((r) => r.address === provider);
									return (
										<ProviderEmergencyRow
											key={provider}
											vaultAddress={vaultAddress}
											provider={provider}
											providerName={row?.name ?? null}
											status={row?.status ?? 0}
											abi={ernVaultV2Abi}
											writeContractAsync={writeContractAsync}
											onSuccess={refetchAll}
										/>
									);
								})}
							</div>
						</section>
					)}
				</>
			)}
		</div>
	);
}

function ProviderEmergencyRow({
	vaultAddress,
	provider,
	providerName,
	status,
	abi,
	writeContractAsync,
	onSuccess,
}: {
	vaultAddress: Address;
	provider: Address;
	providerName: string | null;
	status: number;
	abi: readonly unknown[];
	writeContractAsync: ReturnType<typeof useWriteContract>["writeContractAsync"];
	onSuccess?: () => void;
}) {
	const chainId = useChainId();
	const txFlow = useTransactionFlow();

	useEffect(() => {
		if (txFlow.isSuccess) onSuccess?.();
	}, [txFlow.isSuccess, onSuccess]);
	const isActive = status === 0;
	const isPaused = status === 1;
	const isExited = status === 2;

	const run = async (
		fn: "pauseProvider" | "unpauseProvider" | "emergencyExitProvider",
	) => {
		if (!writeContractAsync) return;
		await txFlow.execute({}, async () => {
			const hash = await writeContractAsync({
				address: vaultAddress,
				abi,
				functionName: fn,
				args: [provider],
			});
			return hash;
		});
	};

	return (
		<Card>
			<CardHeader className="pb-2">
				<CardTitle className="flex items-center gap-2 text-sm">
					{providerName && <span className="font-medium">{providerName}</span>}
					<span className="font-mono text-muted-foreground">{provider}</span>
					<ProviderStatusBadge status={status} />
				</CardTitle>
			</CardHeader>
			<CardContent className="flex flex-wrap gap-2">
				<Tooltip>
					<TooltipTrigger render={<span />}>
						<Button
							size="sm"
							variant="soft"
							disabled={txFlow.isPending || isPaused || isExited}
							onClick={() => run("pauseProvider")}
						>
							{txFlow.isPending ? "..." : "Pause"}
						</Button>
					</TooltipTrigger>
					<TooltipContent>
						Exclude from deposits/withdrawals/rebalance but keep counting in
						totalAssets (no share-price impact)
					</TooltipContent>
				</Tooltip>
				<Tooltip>
					<TooltipTrigger render={<span />}>
						<Button
							size="sm"
							variant="soft"
							disabled={txFlow.isPending || isActive || isExited}
							onClick={() => run("unpauseProvider")}
						>
							{txFlow.isPending ? "..." : "Unpause"}
						</Button>
					</TooltipTrigger>
					<TooltipContent>
						Restore a paused provider to active operation
					</TooltipContent>
				</Tooltip>
				<Tooltip>
					<TooltipTrigger render={<span />}>
						<Button
							size="sm"
							variant="solid"
							colorScheme="destructive"
							disabled={txFlow.isPending || isExited}
							onClick={() => run("emergencyExitProvider")}
						>
							{txFlow.isPending ? "..." : "Emergency Exit"}
						</Button>
					</TooltipTrigger>
					<TooltipContent>
						Permanently exit: withdraw all funds to HodlProvider. Irreversible.
					</TooltipContent>
				</Tooltip>
				<TransactionFlowErrorBanner
					flow={{
						isError: txFlow.isError,
						errorKey: txFlow.errorKey,
						state: txFlow.state,
					}}
					isRetryable={txFlow.isRetryable}
					onReset={txFlow.reset}
				/>
				{txFlow.isSuccess &&
					txFlow.hash &&
					(() => {
						const txUrl = getExplorerTxUrl(txFlow.hash, chainId);
						return txUrl ? (
							<a
								href={txUrl}
								target="_blank"
								rel="noopener noreferrer"
								className="inline-flex items-center gap-1 text-xs text-success font-mono break-all hover:underline"
							>
								Tx: {txFlow.hash}
								<ArrowSquareOut className="size-3 shrink-0" />
							</a>
						) : (
							<p className="text-xs text-success font-mono break-all">
								Tx: {txFlow.hash}
							</p>
						);
					})()}
			</CardContent>
		</Card>
	);
}

function SetRebalanceTargetsForm({
	vaultAddress,
	providers,
	allocationPlaceholders,
	abi,
	writeContractAsync,
	onSuccess,
}: {
	vaultAddress: Address;
	providers: string[];
	allocationPlaceholders: readonly string[];
	abi: readonly unknown[];
	writeContractAsync: ReturnType<typeof useWriteContract>["writeContractAsync"];
	onSuccess?: () => void;
}) {
	const [values, setValues] = useState<string[]>(() => providers.map(() => ""));
	const previousProvidersRef = useRef<string[]>(providers);
	const txFlow = useTransactionFlow();

	useEffect(() => {
		if (txFlow.isSuccess) onSuccess?.();
	}, [txFlow.isSuccess, onSuccess]);

	useEffect(() => {
		setValues((previousValues) => {
			const valuesByProvider = new Map(
				previousProvidersRef.current.map((provider, index) => [
					provider,
					previousValues[index] ?? "",
				]),
			);
			previousProvidersRef.current = providers;
			return providers.map((provider) => valuesByProvider.get(provider) ?? "");
		});
	}, [providers]);

	const handleSubmit = async (e: React.FormEvent) => {
		e.preventDefault();
		if (!writeContractAsync) return;
		const allocations = values.map((v, i) =>
			BigInt((v.trim() || allocationPlaceholders[i] || "0").trim()),
		);
		await txFlow.execute({}, async () => {
			const hash = await writeContractAsync({
				address: vaultAddress,
				abi,
				functionName: "setRebalanceTargets",
				args: [allocations],
			});
			return hash;
		});
	};

	return (
		<Card>
			<CardHeader className="pb-3">
				<CardTitle className="text-sm font-medium">
					setRebalanceTargets
				</CardTitle>
				<p className="text-xs text-muted-foreground">
					Update target allocation ratios without moving funds. New deposits and
					withdrawals follow the new ratios immediately.
				</p>
			</CardHeader>
			<CardContent>
				<form onSubmit={handleSubmit} className="space-y-3">
					<AllocationInput
						providers={providers}
						values={values}
						onChange={setValues}
						placeholders={allocationPlaceholders}
						disabled={txFlow.isPending}
					/>
					<Button
						variant="solid"
						colorScheme="primary"
						type="submit"
						size="sm"
						disabled={txFlow.isPending}
						className="w-full"
					>
						{txFlow.isPending ? "..." : "Set Targets"}
					</Button>
					<TransactionFlowErrorBanner
						flow={{
							isError: txFlow.isError,
							errorKey: txFlow.errorKey,
							state: txFlow.state,
						}}
						isRetryable={txFlow.isRetryable}
						onReset={txFlow.reset}
					/>
				</form>
			</CardContent>
		</Card>
	);
}

function RebalanceForm({
	vaultAddress,
	providers,
	allocationPlaceholders,
	abi,
	writeContractAsync,
	onSuccess,
}: {
	vaultAddress: Address;
	providers: string[];
	allocationPlaceholders: readonly string[];
	abi: readonly unknown[];
	writeContractAsync: ReturnType<typeof useWriteContract>["writeContractAsync"];
	onSuccess?: () => void;
}) {
	const [values, setValues] = useState<string[]>(() => providers.map(() => ""));
	const previousProvidersRef = useRef<string[]>(providers);
	const txFlow = useTransactionFlow();

	useEffect(() => {
		if (txFlow.isSuccess) onSuccess?.();
	}, [txFlow.isSuccess, onSuccess]);

	useEffect(() => {
		setValues((previousValues) => {
			const valuesByProvider = new Map(
				previousProvidersRef.current.map((provider, index) => [
					provider,
					previousValues[index] ?? "",
				]),
			);
			previousProvidersRef.current = providers;
			return providers.map((provider) => valuesByProvider.get(provider) ?? "");
		});
	}, [providers]);

	const handleSubmit = async (e: React.FormEvent) => {
		e.preventDefault();
		if (!writeContractAsync) return;
		const allocations = values.map((v, i) =>
			BigInt((v.trim() || allocationPlaceholders[i] || "0").trim()),
		);
		await txFlow.execute({}, async () => {
			const hash = await writeContractAsync({
				address: vaultAddress,
				abi,
				functionName: "rebalance",
				args: [allocations],
			});
			return hash;
		});
	};

	return (
		<Card>
			<CardHeader className="pb-3">
				<CardTitle className="text-sm font-medium">rebalance</CardTitle>
				<p className="text-xs text-muted-foreground">
					Set new target ratios and move funds across providers in one
					transaction. Subject to cooldown.
				</p>
			</CardHeader>
			<CardContent>
				<form onSubmit={handleSubmit} className="space-y-3">
					<AllocationInput
						providers={providers}
						values={values}
						onChange={setValues}
						placeholders={allocationPlaceholders}
						disabled={txFlow.isPending}
					/>
					<Button
						variant="solid"
						colorScheme="primary"
						type="submit"
						size="sm"
						disabled={txFlow.isPending}
						className="w-full"
					>
						{txFlow.isPending ? "..." : "Rebalance"}
					</Button>
					<TransactionFlowErrorBanner
						flow={{
							isError: txFlow.isError,
							errorKey: txFlow.errorKey,
							state: txFlow.state,
						}}
						isRetryable={txFlow.isRetryable}
						onReset={txFlow.reset}
					/>
				</form>
			</CardContent>
		</Card>
	);
}

function MoveFundsForm({
	vaultAddress,
	abi,
	writeContractAsync,
	onSuccess,
	fromIndexPlaceholder = "0",
	toIndexPlaceholder = "1",
	amountPlaceholder = "2500000000000000000",
}: {
	vaultAddress: Address;
	abi: readonly unknown[];
	writeContractAsync: ReturnType<typeof useWriteContract>["writeContractAsync"];
	onSuccess?: () => void;
	fromIndexPlaceholder?: string;
	toIndexPlaceholder?: string;
	amountPlaceholder?: string;
}) {
	return (
		<ContractWriteForm
			title="moveFunds"
			description="Move funds between two providers by index. Reverts unless overall allocation drift decreases. No cooldown."
			fields={[
				{
					name: "fromIndex",
					label: "From index",
					type: "number",
					placeholder: fromIndexPlaceholder,
				},
				{
					name: "toIndex",
					label: "To index",
					type: "number",
					placeholder: toIndexPlaceholder,
				},
				{
					name: "amount",
					label: "Amount",
					type: "number",
					placeholder: amountPlaceholder,
				},
			]}
			onSubmit={async (values) => {
				if (!writeContractAsync) throw new Error("Write not ready");
				const movements = [
					{
						fromIndex: BigInt(values.fromIndex || "0"),
						toIndex: BigInt(values.toIndex || "0"),
						amount: BigInt(values.amount || "0"),
					},
				];
				const hash = await writeContractAsync({
					address: vaultAddress,
					abi,
					functionName: "moveFunds",
					args: [movements],
				});
				return hash;
			}}
			submitLabel="Move"
			onSuccess={onSuccess}
		/>
	);
}
