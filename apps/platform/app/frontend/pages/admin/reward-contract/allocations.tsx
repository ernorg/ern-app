"use client";

import { Head, Link, router, usePage } from "@inertiajs/react";
import {
	ArrowSquareOut,
	ArrowsClockwise,
	CheckCircle,
	Clock,
	Play,
	SpinnerGap,
	XCircle,
} from "@phosphor-icons/react";
import { type ReactNode, useState } from "react";
import {
	Badge,
	Button,
	Card,
	CardContent,
	CardHeader,
	CardTitle,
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

interface RewardAllocation {
	id: number;
	status: string;
	total_amount: string;
	allocations_count: number;
	allocations_data: Record<string, string>;
	transaction_hash: string | null;
	error_message: string | null;
	submitted_at: string | null;
	confirmed_at: string | null;
	created_at: string;
}

interface PaginationMeta {
	current_page: number;
	total_pages: number;
	total_count: number;
	per_page: number;
}

interface PageProps {
	allocations: RewardAllocation[];
	pagination: PaginationMeta;
	status_filter: string;
	next_scheduled_at: string;
	unallocated_rewards_count: number;
	explorer_url_base: string;
	chain_id: string;
	[key: string]: unknown;
}

function formatAddress(address: string | undefined): string {
	if (!address) return "-";
	return `${address.slice(0, 6)}...${address.slice(-4)}`;
}

function formatBtcAmount(amount: string | number | undefined): string {
	if (!amount) return "-";
	try {
		const num = BigInt(amount);
		// WBTC has 8 decimals
		const formatted = Number(num) / 10 ** 8;
		return formatted.toLocaleString(undefined, { maximumFractionDigits: 8 });
	} catch {
		return amount.toString();
	}
}

function StatusBadge({ status }: { status: string }) {
	const variants: Record<
		string,
		{
			variant: "default" | "secondary" | "destructive" | "outline";
			icon: ReactNode;
			className?: string;
		}
	> = {
		pending: { variant: "secondary", icon: <Clock className="size-3 mr-1" /> },
		submitted: {
			variant: "outline",
			icon: <SpinnerGap className="size-3 mr-1 animate-spin" />,
		},
		confirmed: {
			variant: "default",
			icon: <CheckCircle className="size-3 mr-1" />,
			className: "bg-success hover:bg-success/80",
		},
		failed: {
			variant: "destructive",
			icon: <XCircle className="size-3 mr-1" />,
		},
	};

	const { variant, icon, className } = variants[status] || {
		variant: "secondary" as const,
		icon: null,
	};

	return (
		<Badge
			variant={variant}
			className={`flex items-center w-fit ${className || ""}`}
		>
			{icon}
			{status.charAt(0).toUpperCase() + status.slice(1)}
		</Badge>
	);
}

function AdminRewardAllocations() {
	const page = usePage<PageProps>();
	const {
		allocations,
		pagination,
		status_filter,
		next_scheduled_at,
		unallocated_rewards_count,
		explorer_url_base,
		chain_id,
	} = page.props;

	const [isTriggering, setIsTriggering] = useState(false);
	const [isSyncing, setIsSyncing] = useState(false);
	const [statusFilter, setStatusFilter] = useState(status_filter);

	const handleStatusChange = (value: string) => {
		setStatusFilter(value);
		router.get(
			"/admin/reward-contract/allocations",
			{
				status: value === "all" ? undefined : value,
				page: 1,
			},
			{
				preserveState: false,
			},
		);
	};

	const handlePageChange = (pageNum: number) => {
		router.get(
			"/admin/reward-contract/allocations",
			{
				status: statusFilter === "all" ? undefined : statusFilter,
				page: pageNum,
			},
			{
				preserveState: true,
				preserveScroll: true,
			},
		);
	};

	const handleTriggerAllocation = async () => {
		if (
			!confirm(
				"Are you sure you want to manually trigger an allocation? This will bypass the time window check.",
			)
		) {
			return;
		}

		setIsTriggering(true);
		router.post(
			"/admin/reward-contract/allocations",
			{},
			{
				onFinish: () => setIsTriggering(false),
			},
		);
	};

	const handleSync = () => {
		setIsSyncing(true);
		router.post(
			"/admin/reward-contract/allocations/sync",
			{},
			{
				onFinish: () => setIsSyncing(false),
			},
		);
	};

	const nextScheduledDate = new Date(next_scheduled_at);
	const timeUntilNext = nextScheduledDate.getTime() - Date.now();
	const daysUntilNext = Math.floor(timeUntilNext / (1000 * 60 * 60 * 24));
	const hoursUntilNext = Math.floor(
		(timeUntilNext % (1000 * 60 * 60 * 24)) / (1000 * 60 * 60),
	);

	return (
		<>
			<Head title="Admin - Reward Allocations" />
			<div className="space-y-6">
				<div className="flex items-start justify-between">
					<div>
						<h1 className="text-3xl font-bold tracking-tight">
							Reward Allocations
						</h1>
						<p className="text-muted-foreground mt-2">
							Manage on-chain reward allocations via the RewardsDistributor
							contract
						</p>
					</div>
					<div className="flex gap-2">
						<Button
							variant="soft"
							onClick={handleSync}
							disabled={isSyncing}
							className="gap-2"
							size="sm"
						>
							{isSyncing ? (
								<SpinnerGap className="size-4 animate-spin" />
							) : (
								<ArrowsClockwise className="size-4" />
							)}
							Sync Statuses
						</Button>
						<Button
							variant="solid"
							colorScheme="primary"
							onClick={handleTriggerAllocation}
							disabled={isTriggering || unallocated_rewards_count === 0}
							className="gap-2"
							size="sm"
						>
							{isTriggering ? (
								<SpinnerGap className="size-4 animate-spin" />
							) : (
								<Play className="size-4" />
							)}
							Trigger Allocation
						</Button>
					</div>
				</div>

				{/* Status Cards */}
				<div className="grid gap-4 md:grid-cols-2">
					<Card>
						<CardHeader className="pb-2">
							<CardTitle className="text-sm font-medium text-muted-foreground">
								Next Scheduled Allocation
							</CardTitle>
						</CardHeader>
						<CardContent>
							<div className="flex items-center gap-2">
								<Clock className="size-4 text-muted-foreground" />
								<span className="text-lg font-semibold">
									{nextScheduledDate.toLocaleDateString(undefined, {
										weekday: "short",
										month: "short",
										day: "numeric",
										hour: "2-digit",
										minute: "2-digit",
									})}
								</span>
							</div>
							<p className="text-sm text-muted-foreground mt-1">
								In {daysUntilNext}d {hoursUntilNext}h
							</p>
						</CardContent>
					</Card>

					<Card>
						<CardHeader className="pb-2">
							<CardTitle className="text-sm font-medium text-muted-foreground">
								Pending Rewards
							</CardTitle>
						</CardHeader>
						<CardContent>
							<div className="text-lg font-semibold">
								{unallocated_rewards_count} unallocated
							</div>
							<p className="text-sm text-muted-foreground mt-1">
								Referral rewards waiting to be allocated on-chain
							</p>
						</CardContent>
					</Card>
				</div>

				{/* Filters */}
				<Card>
					<CardHeader>
						<CardTitle>Filters</CardTitle>
					</CardHeader>
					<CardContent>
						<div className="flex gap-4">
							<div className="w-48">
								<Select
									value={statusFilter || "all"}
									onValueChange={(v) => v && handleStatusChange(v)}
								>
									<SelectTrigger>
										<SelectValue placeholder="Filter by status" />
									</SelectTrigger>
									<SelectContent>
										<SelectItem value="all">All Statuses</SelectItem>
										<SelectItem value="pending">Pending</SelectItem>
										<SelectItem value="submitted">Submitted</SelectItem>
										<SelectItem value="confirmed">Confirmed</SelectItem>
										<SelectItem value="failed">Failed</SelectItem>
									</SelectContent>
								</Select>
							</div>
						</div>
					</CardContent>
				</Card>

				{/* Allocations Table */}
				<Card>
					<CardHeader>
						<div className="flex items-center justify-between">
							<CardTitle>Allocation History</CardTitle>
							<Badge variant="secondary">{pagination.total_count} total</Badge>
						</div>
					</CardHeader>
					<CardContent>
						{allocations.length === 0 ? (
							<div className="text-center py-12 text-muted-foreground">
								<p>No allocations found</p>
							</div>
						) : (
							<>
								<div className="overflow-x-auto">
									<table className="w-full">
										<thead>
											<tr className="border-b">
												<th className="text-left py-3 px-4 font-medium">
													Status
												</th>
												<th className="text-left py-3 px-4 font-medium">
													Total Amount
												</th>
												<th className="text-left py-3 px-4 font-medium">
													Recipients
												</th>
												<th className="text-left py-3 px-4 font-medium">
													Transaction
												</th>
												<th className="text-left py-3 px-4 font-medium">
													Created
												</th>
												<th className="text-left py-3 px-4 font-medium">
													Confirmed
												</th>
											</tr>
										</thead>
										<tbody>
											{allocations.map((allocation) => (
												<tr
													key={allocation.id}
													className="border-b hover:bg-card-hover"
												>
													<td className="py-3 px-4">
														<StatusBadge status={allocation.status} />
														{allocation.error_message && (
															<div
																className="text-xs text-destructive mt-1 max-w-xs truncate"
																title={allocation.error_message}
															>
																{allocation.error_message}
															</div>
														)}
													</td>
													<td className="py-3 px-4">
														<code className="text-sm font-mono font-semibold text-success">
															{formatBtcAmount(allocation.total_amount)} wBTC
														</code>
													</td>
													<td className="py-3 px-4">
														<span className="text-sm">
															{allocation.allocations_count} wallets
														</span>
													</td>
													<td className="py-3 px-4">
														{allocation.transaction_hash ? (
															<div className="flex items-center gap-2">
																<Link
																	href={`/admin/reward-contract/allocations/${allocation.id}`}
																	className="text-primary hover:underline"
																>
																	<code className="text-xs font-mono">
																		{formatAddress(allocation.transaction_hash)}
																	</code>
																</Link>
																<a
																	href={getExplorerUrl(
																		allocation.transaction_hash,
																		explorer_url_base,
																		chain_id,
																	)}
																	target="_blank"
																	rel="noopener noreferrer"
																	className="text-muted-foreground hover:text-primary"
																>
																	<ArrowSquareOut className="size-3" />
																</a>
															</div>
														) : (
															<Link
																href={`/admin/reward-contract/allocations/${allocation.id}`}
																className="text-sm text-muted-foreground hover:text-primary hover:underline"
															>
																View Details
															</Link>
														)}
													</td>
													<td className="py-3 px-4 text-sm text-muted-foreground">
														{new Date(allocation.created_at).toLocaleString()}
													</td>
													<td className="py-3 px-4 text-sm text-muted-foreground">
														{allocation.confirmed_at
															? new Date(
																	allocation.confirmed_at,
																).toLocaleString()
															: "-"}
													</td>
												</tr>
											))}
										</tbody>
									</table>
								</div>

								{pagination.total_pages > 1 && (
									<div className="flex items-center justify-between mt-6 pt-4 border-t">
										<div className="text-sm text-muted-foreground">
											Showing{" "}
											{(pagination.current_page - 1) * pagination.per_page + 1}{" "}
											to{" "}
											{Math.min(
												pagination.current_page * pagination.per_page,
												pagination.total_count,
											)}{" "}
											of {pagination.total_count} allocations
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
							</>
						)}
					</CardContent>
				</Card>
			</div>
		</>
	);
}

AdminRewardAllocations.layout = (page: ReactNode) => (
	<AdminLayout>{page}</AdminLayout>
);

export default AdminRewardAllocations;
