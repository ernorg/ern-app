"use client";

import { Head, router, usePage } from "@inertiajs/react";
import {
	ArrowSquareOut,
	ArrowsClockwise,
	CalendarBlank,
	Clock,
	MagnifyingGlass,
	Play,
	TrendUp,
} from "@phosphor-icons/react";
import { type ReactNode, useState } from "react";
import { toast } from "sonner";
import {
	Badge,
	Button,
	Card,
	CardContent,
	CardHeader,
	CardTitle,
	Input,
	Pagination,
	PaginationContent,
	PaginationItem,
	PaginationNext,
	PaginationPrevious,
	Select,
	SelectContent,
	SelectItem,
	SelectTrigger,
	SelectValue,
} from "ui";
import AdminLayout from "@/layouts/admin-layout";
import { getExplorerUrl } from "@/lib/explorer-urls";
import { apiFetch } from "@/lib/utils";

interface WalletSnapshot {
	wallet_address: string;
	balance: string;
	percentage: number;
}

interface Harvest {
	id: number;
	transaction_hash: string;
	block_hash: string;
	block_number: number;
	block_timestamp: string | null;
	contract_address: string;
	underlying_yield: string;
	reward_bought: string;
	fee_taken: string;
	cumulative_reward_per_share: string;
	total_supply: string | null;
	wallet_snapshots: WalletSnapshot[];
	created_at: string;
}

interface PaginationMeta {
	current_page: number;
	total_pages: number;
	total_count: number;
	per_page: number;
}

interface HarvestStats {
	last_harvest: {
		id: number;
		transaction_hash: string;
		created_at: string;
		underlying_yield: string;
		reward_bought: string;
	} | null;
	last_harvest_at: string | null;
	next_harvest_at: string;
	interval_hours: number;
}

interface Contract {
	id: number;
	name: string;
	address: string;
}

interface PageProps {
	harvests: Harvest[];
	pagination: PaginationMeta;
	search: string;
	contract_address: string;
	default_contract_address: string | null;
	explorer_url_base: string;
	chain_id: string;
	stats: HarvestStats;
	contracts: Contract[];
	[key: string]: unknown;
}

function formatAddress(address: string | undefined): string {
	if (!address) return "-";
	return `${address.slice(0, 6)}...${address.slice(-4)}`;
}

function formatUsd(amount: string | number | undefined): string {
	if (!amount) return "-";
	try {
		const num = BigInt(amount);
		const formatted = Number(num) / 10 ** 6;
		return (
			"$" +
			formatted.toLocaleString(undefined, {
				minimumFractionDigits: 2,
				maximumFractionDigits: 2,
			})
		);
	} catch {
		return amount.toString();
	}
}

function formatBtc(amount: string | number | undefined): string {
	if (!amount) return "-";
	try {
		const num = BigInt(amount);
		const formatted = Number(num) / 10 ** 8;
		return `${formatted.toLocaleString(undefined, {
			minimumFractionDigits: 8,
			maximumFractionDigits: 8,
		})} BTC`;
	} catch {
		return amount.toString();
	}
}

function formatTimeAgo(dateString: string | null): string {
	if (!dateString) return "Never";
	const date = new Date(dateString);
	const now = new Date();
	const diffMs = now.getTime() - date.getTime();
	const diffMins = Math.floor(diffMs / 60000);
	const diffHours = Math.floor(diffMins / 60);
	const diffDays = Math.floor(diffHours / 24);

	if (diffMins < 1) return "Just now";
	if (diffMins < 60) return `${diffMins}m ago`;
	if (diffHours < 24) return `${diffHours}h ago`;
	return `${diffDays}d ago`;
}

function formatTimeUntil(dateString: string): string {
	const date = new Date(dateString);
	const now = new Date();
	const diffMs = date.getTime() - now.getTime();

	if (diffMs <= 0) return "Now";

	const diffMins = Math.floor(diffMs / 60000);
	const diffHours = Math.floor(diffMins / 60);

	if (diffMins < 60) return `in ${diffMins}m`;
	return `in ${diffHours}h ${diffMins % 60}m`;
}

function AdminHarvests() {
	const page = usePage<PageProps>();
	const {
		harvests,
		pagination,
		search: initialSearch,
		contract_address: initialContractAddress,
		explorer_url_base,
		chain_id,
		stats,
		contracts,
	} = page.props;
	const [search, setSearch] = useState(initialSearch);
	const [contractAddress, setContractAddress] = useState(
		initialContractAddress,
	);
	const [isTriggering, setIsTriggering] = useState(false);
	const [isSyncing, setIsSyncing] = useState(false);

	const handleTriggerHarvest = async () => {
		setIsTriggering(true);
		try {
			const res = await apiFetch("/admin/contract/harvests/trigger.json", {
				method: "POST",
				headers: { Accept: "application/json" },
			});
			const data = (await res.json()) as { message?: string };
			if (res.ok) {
				toast.success(data.message ?? "Harvest triggered");
			} else {
				toast.error(data.message ?? "Trigger failed");
			}
		} catch {
			toast.error("Failed to trigger harvest");
		} finally {
			setIsTriggering(false);
			router.reload();
		}
	};

	const handleSyncHarvests = async () => {
		setIsSyncing(true);
		try {
			const res = await apiFetch("/admin/contract/harvests/sync.json", {
				method: "POST",
				headers: { Accept: "application/json" },
			});
			const data = (await res.json()) as { message?: string };
			if (res.ok) {
				toast.success(data.message ?? "Sync started");
			} else {
				toast.error(data.message ?? "Sync failed");
			}
		} catch {
			toast.error("Failed to sync harvests");
		} finally {
			setIsSyncing(false);
			router.reload();
		}
	};

	const handleSearch = (e: React.FormEvent) => {
		e.preventDefault();
		router.get(
			"/admin/contract/harvests",
			{
				search: search || undefined,
				contract_address: contractAddress || undefined,
				page: 1,
			},
			{
				preserveState: false,
			},
		);
	};

	const handleContractAddressChange = (value: string) => {
		setContractAddress(value);
		router.get(
			"/admin/contract/harvests",
			{
				search,
				contract_address: value || undefined,
				page: 1,
			},
			{
				preserveState: true,
				preserveScroll: true,
			},
		);
	};

	const handlePageChange = (pageNum: number) => {
		router.get(
			"/admin/contract/harvests",
			{
				search,
				contract_address: contractAddress,
				page: pageNum,
			},
			{
				preserveState: true,
				preserveScroll: true,
			},
		);
	};

	return (
		<>
			<Head title="Harvests" />
			<div className="space-y-6">
				<div className="flex items-center justify-between">
					<div>
						<h1 className="text-3xl font-bold tracking-tight">Harvests</h1>
						<p className="text-muted-foreground mt-2">
							View all harvest events and their details
						</p>
					</div>
					<div className="flex gap-2">
						<Button
							variant="soft"
							onClick={handleSyncHarvests}
							disabled={isSyncing}
							size="sm"
						>
							<ArrowsClockwise
								className={`size-4 mr-2 ${isSyncing ? "animate-spin" : ""}`}
							/>
							Sync Harvests
						</Button>
						<Button
							variant="solid"
							colorScheme="primary"
							onClick={handleTriggerHarvest}
							disabled={isTriggering}
							size="sm"
						>
							<Play
								className={`size-4 mr-2 ${isTriggering ? "animate-pulse" : ""}`}
							/>
							Trigger Harvest
						</Button>
					</div>
				</div>

				<div className="grid grid-cols-1 md:grid-cols-3 gap-4">
					<Card>
						<CardContent className="pt-6">
							<div className="flex items-center gap-3">
								<div className="p-2 bg-primary/10 rounded-lg">
									<Clock className="size-5 text-primary" />
								</div>
								<div>
									<p className="text-sm text-muted-foreground">Last Harvest</p>
									<p className="text-lg font-semibold">
										{formatTimeAgo(stats.last_harvest_at)}
									</p>
								</div>
							</div>
							{stats.last_harvest && (
								<div className="mt-3 pt-3 border-t text-sm text-muted-foreground">
									<span className="font-medium text-success">
										{formatBtc(stats.last_harvest.reward_bought)}
									</span>{" "}
									bought
								</div>
							)}
						</CardContent>
					</Card>

					<Card>
						<CardContent className="pt-6">
							<div className="flex items-center gap-3">
								<div className="p-2 bg-primary/10 rounded-lg">
									<CalendarBlank className="size-5 text-primary" />
								</div>
								<div>
									<p className="text-sm text-muted-foreground">Next Harvest</p>
									<p className="text-lg font-semibold">
										{formatTimeUntil(stats.next_harvest_at)}
									</p>
								</div>
							</div>
							<div className="mt-3 pt-3 border-t text-sm text-muted-foreground">
								Interval: every {stats.interval_hours}h
							</div>
						</CardContent>
					</Card>

					<Card>
						<CardContent className="pt-6">
							<div className="flex items-center gap-3">
								<div className="p-2 bg-primary/10 rounded-lg">
									<TrendUp className="size-5 text-primary" />
								</div>
								<div>
									<p className="text-sm text-muted-foreground">
										Total Harvests
									</p>
									<p className="text-lg font-semibold">
										{pagination.total_count}
									</p>
								</div>
							</div>
						</CardContent>
					</Card>
				</div>

				<Card>
					<CardHeader>
						<CardTitle>Filters</CardTitle>
					</CardHeader>
					<CardContent>
						<form onSubmit={handleSearch} className="flex gap-4">
							<div className="flex-1">
								<Input
									placeholder="Search by transaction hash..."
									value={search}
									onChange={(e) => setSearch(e.target.value)}
									className="w-full"
								/>
							</div>
							<div className="flex-1">
								<Select
									value={contractAddress || "all"}
									onValueChange={(v) =>
										v && handleContractAddressChange(v === "all" ? "" : v)
									}
								>
									<SelectTrigger>
										<SelectValue placeholder="All contracts" />
									</SelectTrigger>
									<SelectContent>
										<SelectItem value="all">All contracts</SelectItem>
										{contracts.map((contract) => (
											<SelectItem key={contract.id} value={contract.address}>
												{contract.name}
											</SelectItem>
										))}
									</SelectContent>
								</Select>
							</div>
							<Button
								type="submit"
								variant="solid"
								colorScheme="primary"
								data-admin-allowed
								size="sm"
							>
								<MagnifyingGlass className="size-4 mr-2" />
								Search
							</Button>
						</form>
					</CardContent>
				</Card>

				<Card>
					<CardHeader>
						<div className="flex items-center justify-between">
							<CardTitle>Harvest Events</CardTitle>
							<Badge variant="secondary">{pagination.total_count} total</Badge>
						</div>
					</CardHeader>
					<CardContent>
						{harvests.length === 0 ? (
							<div className="text-center py-12 text-muted-foreground">
								<TrendUp className="h-12 w-12 mx-auto mb-4 opacity-50" />
								<p>No harvests found</p>
							</div>
						) : (
							<div className="overflow-x-auto">
								<table className="w-full">
									<thead>
										<tr className="border-b text-left">
											<th className="pb-3 text-sm font-medium text-muted-foreground">
												Transaction
											</th>
											<th className="pb-3 text-sm font-medium text-muted-foreground">
												Contract
											</th>
											<th className="pb-3 text-sm font-medium text-muted-foreground text-right">
												Underlying Yield
											</th>
											<th className="pb-3 text-sm font-medium text-muted-foreground text-right">
												Reward Bought
											</th>
											<th className="pb-3 text-sm font-medium text-muted-foreground text-right">
												Fee Taken
											</th>
											<th className="pb-3 text-sm font-medium text-muted-foreground text-right">
												Total Assets
											</th>
											<th className="pb-3 text-sm font-medium text-muted-foreground text-right">
												Date
											</th>
										</tr>
									</thead>
									<tbody>
										{harvests.map((harvest) => (
											<tr
												key={harvest.id}
												className="border-b last:border-b-0 hover:bg-card-hover cursor-pointer transition-colors"
												onClick={() =>
													router.visit(`/admin/contract/harvests/${harvest.id}`)
												}
											>
												<td className="py-3">
													<div className="flex items-center gap-2">
														<code className="text-sm">
															{formatAddress(harvest.transaction_hash)}
														</code>
														<a
															href={getExplorerUrl(
																harvest.transaction_hash,
																explorer_url_base,
																chain_id,
															)}
															target="_blank"
															rel="noopener noreferrer"
															className="text-primary hover:underline"
															onClick={(e) => e.stopPropagation()}
														>
															<ArrowSquareOut className="size-4" />
														</a>
													</div>
												</td>
												<td className="py-3">
													<span className="text-sm">
														{contracts.find(
															(c) =>
																c.address.toLowerCase() ===
																harvest.contract_address?.toLowerCase(),
														)?.name || formatAddress(harvest.contract_address)}
													</span>
												</td>
												<td className="py-3 text-right">
													<span className="text-sm font-medium">
														{formatUsd(harvest.underlying_yield)}
													</span>
												</td>
												<td className="py-3 text-right">
													<span className="text-sm font-medium text-success">
														{formatBtc(harvest.reward_bought)}
													</span>
												</td>
												<td className="py-3 text-right">
													<span className="text-sm font-medium text-destructive">
														{formatBtc(harvest.fee_taken)}
													</span>
												</td>
												<td className="py-3 text-right">
													<span className="text-sm font-medium">
														{harvest.total_supply
															? formatUsd(harvest.total_supply)
															: "-"}
													</span>
												</td>
												<td className="py-3 text-right">
													<span className="text-sm text-muted-foreground">
														{harvest.block_timestamp
															? new Date(
																	harvest.block_timestamp,
																).toLocaleString()
															: new Date(harvest.created_at).toLocaleString()}
													</span>
												</td>
											</tr>
										))}
									</tbody>
								</table>
							</div>
						)}

						{pagination.total_pages > 1 && (
							<div className="flex items-center justify-between mt-6 pt-4 border-t">
								<div className="text-sm text-muted-foreground">
									Showing{" "}
									{(pagination.current_page - 1) * pagination.per_page + 1} to{" "}
									{Math.min(
										pagination.current_page * pagination.per_page,
										pagination.total_count,
									)}{" "}
									of {pagination.total_count} harvests
								</div>
								<Pagination>
									<PaginationContent>
										<PaginationItem>
											<PaginationPrevious
												render={<button type="button" />}
												onClick={() =>
													handlePageChange(pagination.current_page - 1)
												}
												aria-disabled={pagination.current_page === 1}
												className={
													pagination.current_page === 1
														? "pointer-events-none opacity-50"
														: ""
												}
											/>
										</PaginationItem>
										<PaginationItem>
											<PaginationNext
												render={<button type="button" />}
												onClick={() =>
													handlePageChange(pagination.current_page + 1)
												}
												aria-disabled={
													pagination.current_page === pagination.total_pages
												}
												className={
													pagination.current_page === pagination.total_pages
														? "pointer-events-none opacity-50"
														: ""
												}
											/>
										</PaginationItem>
									</PaginationContent>
								</Pagination>
							</div>
						)}
					</CardContent>
				</Card>
			</div>
		</>
	);
}

AdminHarvests.layout = (page: ReactNode) => <AdminLayout>{page}</AdminLayout>;

export default AdminHarvests;
