"use client";

import { Head, router, usePage } from "@inertiajs/react";
import { ArrowSquareOut, MagnifyingGlass } from "@phosphor-icons/react";
import type { ReactNode } from "react";
import {
	Badge,
	Card,
	CardContent,
	CardHeader,
	CardTitle,
	Input,
	Pagination,
	PaginationContent,
	PaginationEllipsis,
	PaginationItem,
	PaginationLink,
	PaginationNext,
	PaginationPrevious,
	Select,
	SelectContent,
	SelectItem,
	SelectTrigger,
	SelectValue,
} from "ui";
import AdminLayout from "@/layouts/admin-layout";
import {
	getAddressExplorerUrl,
	getBlockExplorerUrl,
	getExplorerUrl,
} from "@/lib/explorer-urls";

interface ContractEvent {
	id: number;
	event_name: string;
	transaction_hash: string;
	block_number: number;
	block_timestamp: string | null;
	args: Record<string, string | number | boolean>;
	processed_at: string | null;
	created_at: string;
	contract_address: string;
}

interface Contract {
	id: number;
	name: string;
	address: string;
	last_indexed_block: number;
}

interface PaginationMeta {
	current_page: number;
	total_pages: number;
	total_count: number;
	per_page: number;
}

interface PageProps {
	events: ContractEvent[];
	pagination: PaginationMeta;
	search: string;
	event_type: string;
	status: string;
	event_types: string[];
	last_indexed_block: number;
	explorer_url_base: string;
	chain_id: string;
	contracts: Contract[];
	[key: string]: unknown;
}

function formatAddress(address: string | undefined): string {
	if (!address) return "-";
	return `${address.slice(0, 6)}...${address.slice(-4)}`;
}

function formatAmount(amount: string | number | boolean | undefined): string {
	if (amount === undefined || amount === null || typeof amount === "boolean")
		return "-";
	const num = BigInt(amount);
	// Assume 6 decimals for USDC-like tokens
	const formatted = Number(num) / 1e6;
	return formatted.toLocaleString(undefined, { maximumFractionDigits: 2 });
}

function AdminEvents() {
	const page = usePage<PageProps>();
	const {
		events,
		pagination,
		search,
		event_type,
		status,
		event_types,
		last_indexed_block,
		explorer_url_base,
		chain_id,
		contracts,
	} = page.props;

	const getContractName = (address: string): string => {
		if (!address) return "-";
		const contract = contracts?.find(
			(c) => c.address?.toLowerCase() === address.toLowerCase(),
		);
		return contract?.name || formatAddress(address);
	};

	const getContractBadgeClass = (address: string): string => {
		if (!address) return "text-foreground border-foreground";
		const name = getContractName(address).toUpperCase();
		if (name.includes("USDC")) {
			return "text-primary border-primary";
		}
		if (name.includes("USDT")) {
			return "text-success border-success";
		}
		return "text-foreground border-foreground";
	};

	const handleSearch = (value: string) => {
		router.get(
			"/admin/events",
			{
				search: value,
				event_type,
				status,
				page: 1,
			},
			{
				preserveState: true,
				preserveScroll: true,
			},
		);
	};

	const handleEventTypeChange = (value: string | null) => {
		if (!value) return;
		router.get(
			"/admin/events",
			{
				search,
				event_type: value === "all" ? "" : value,
				status,
				page: 1,
			},
			{
				preserveState: true,
				preserveScroll: true,
			},
		);
	};

	const handleStatusChange = (value: string | null) => {
		if (!value) return;
		router.get(
			"/admin/events",
			{
				search,
				event_type,
				status: value === "all" ? "" : value,
				page: 1,
			},
			{
				preserveState: true,
				preserveScroll: true,
			},
		);
	};

	const handlePageChange = (pageNum: number) => {
		const clamped = Math.max(1, Math.min(pageNum, pagination.total_pages));
		if (clamped === pagination.current_page) return;

		router.get(
			"/admin/events",
			{
				search,
				event_type,
				status,
				page: clamped,
			},
			{
				preserveState: true,
				preserveScroll: true,
			},
		);
	};

	const getEventBadgeVariant = (eventName: string) => {
		switch (eventName) {
			case "Deposit":
				return "default";
			case "Withdraw":
				return "secondary";
			case "YieldClaimed":
				return "outline";
			case "Harvest":
				return "default";
			case "Transfer":
				return "outline";
			case "Approval":
				return "outline";
			case "OwnershipTransferred":
				return "secondary";
			default:
				return "secondary";
		}
	};

	const renderEventArgs = (event: ContractEvent) => {
		const { args, event_name } = event;

		switch (event_name) {
			case "Deposit":
			case "YieldClaimed":
				return (
					<div className="text-sm space-y-1">
						<div className="flex items-center gap-2">
							<span className="text-muted-foreground">User:</span>
							<code className="font-mono">
								{formatAddress(args.user as string)}
							</code>
							<a
								href={getAddressExplorerUrl(
									args.user as string,
									explorer_url_base,
									chain_id,
								)}
								target="_blank"
								rel="noopener noreferrer"
								className="text-primary hover:underline"
							>
								<ArrowSquareOut className="size-3" />
							</a>
						</div>
						<div>
							<span className="text-muted-foreground">Amount:</span>{" "}
							{formatAmount(args.amount)}
						</div>
					</div>
				);
			case "Withdraw":
				return (
					<div className="text-sm space-y-1">
						<div className="flex items-center gap-2">
							<span className="text-muted-foreground">User:</span>
							<code className="font-mono">
								{formatAddress(args.user as string)}
							</code>
							<a
								href={getAddressExplorerUrl(
									args.user as string,
									explorer_url_base,
									chain_id,
								)}
								target="_blank"
								rel="noopener noreferrer"
								className="text-primary hover:underline"
							>
								<ArrowSquareOut className="size-3" />
							</a>
						</div>
						<div>
							<span className="text-muted-foreground">Amount:</span>{" "}
							{formatAmount(args.amount)}
						</div>
						<div>
							<span className="text-muted-foreground">Fee:</span>{" "}
							{formatAmount(args.fee)}
						</div>
					</div>
				);
			case "Harvest":
				return (
					<div className="text-sm space-y-1">
						<div>
							<span className="text-muted-foreground">Yield:</span>{" "}
							{formatAmount(args.underlyingYield)}
						</div>
						<div>
							<span className="text-muted-foreground">Reward:</span>{" "}
							{formatAmount(args.rewardBought)}
						</div>
						<div>
							<span className="text-muted-foreground">Fee:</span>{" "}
							{formatAmount(args.feeTaken)}
						</div>
					</div>
				);
			case "Transfer":
				return (
					<div className="text-sm space-y-1">
						<div>
							<span className="text-muted-foreground">From:</span>{" "}
							<code className="font-mono">
								{formatAddress(args.from as string)}
							</code>
						</div>
						<div>
							<span className="text-muted-foreground">To:</span>{" "}
							<code className="font-mono">
								{formatAddress(args.to as string)}
							</code>
						</div>
						<div>
							<span className="text-muted-foreground">Value:</span>{" "}
							{formatAmount(args.value)}
						</div>
					</div>
				);
			case "Approval":
				return (
					<div className="text-sm space-y-1">
						<div>
							<span className="text-muted-foreground">Owner:</span>{" "}
							<code className="font-mono">
								{formatAddress(args.owner as string)}
							</code>
						</div>
						<div>
							<span className="text-muted-foreground">Spender:</span>{" "}
							<code className="font-mono">
								{formatAddress(args.spender as string)}
							</code>
						</div>
						<div>
							<span className="text-muted-foreground">Value:</span>{" "}
							{formatAmount(args.value)}
						</div>
					</div>
				);
			case "OwnershipTransferred":
				return (
					<div className="text-sm space-y-1">
						<div>
							<span className="text-muted-foreground">Previous Owner:</span>{" "}
							<code className="font-mono">
								{formatAddress(args.previousOwner as string)}
							</code>
						</div>
						<div>
							<span className="text-muted-foreground">New Owner:</span>{" "}
							<code className="font-mono">
								{formatAddress(args.newOwner as string)}
							</code>
						</div>
					</div>
				);
			default:
				return (
					<div className="text-sm">
						<pre className="text-xs bg-muted p-2 rounded overflow-x-auto">
							{JSON.stringify(args, null, 2)}
						</pre>
					</div>
				);
		}
	};

	return (
		<>
			<Head title="Admin - Contract Events" />

			<Card>
				<CardHeader>
					<div className="flex items-center justify-between">
						<div>
							<CardTitle>Contract Events</CardTitle>
							<p className="text-sm text-muted-foreground">
								On-chain events from the Ern contract
							</p>
						</div>
						<div className="text-sm text-muted-foreground">
							Last indexed block:{" "}
							<code className="font-mono">
								{last_indexed_block.toLocaleString()}
							</code>
						</div>
					</div>
				</CardHeader>
				<CardContent>
					{/* Filters */}
					<div className="flex flex-wrap gap-4 mb-6">
						<div className="flex-1 min-w-[200px]">
							<div className="relative">
								<MagnifyingGlass className="absolute left-3 top-1/2 -translate-y-1/2 size-4 text-muted-foreground" />
								<Input
									placeholder="Search by tx hash or address..."
									value={search}
									onChange={(e) => handleSearch(e.target.value)}
									className="pl-9"
								/>
							</div>
						</div>
						<Select
							value={event_type || "all"}
							onValueChange={handleEventTypeChange}
							aria-label="Filter by event type"
						>
							<SelectTrigger className="w-auto min-w-36">
								<SelectValue placeholder="All Events" />
							</SelectTrigger>
							<SelectContent>
								<SelectItem value="all">All Events</SelectItem>
								{event_types.map((type) => (
									<SelectItem key={type} value={type}>
										{type}
									</SelectItem>
								))}
							</SelectContent>
						</Select>
						<Select
							value={status || "all"}
							onValueChange={handleStatusChange}
							aria-label="Filter by status"
						>
							<SelectTrigger className="w-auto min-w-36">
								<SelectValue placeholder="All Status" />
							</SelectTrigger>
							<SelectContent>
								<SelectItem value="all">All Status</SelectItem>
								<SelectItem value="processed">Processed</SelectItem>
								<SelectItem value="unprocessed">Unprocessed</SelectItem>
							</SelectContent>
						</Select>
					</div>

					{events.length === 0 ? (
						<p className="text-muted-foreground text-center py-8">
							No contract events found
						</p>
					) : (
						<>
							<div className="space-y-4">
								{events.map((event) => (
									<div
										key={event.id}
										className="border rounded-lg p-4 space-y-2"
									>
										<div className="flex items-center justify-between flex-wrap gap-2">
											<div className="flex items-center gap-2 flex-wrap">
												<span className="text-sm text-muted-foreground font-mono">
													#{event.id}
												</span>
												<Badge variant={getEventBadgeVariant(event.event_name)}>
													{event.event_name}
												</Badge>
												<Badge
													variant="outline"
													className={getContractBadgeClass(
														event.contract_address,
													)}
												>
													{getContractName(event.contract_address)}
												</Badge>
												<div className="flex items-center gap-2">
													<span className="text-sm text-muted-foreground">
														Block #{event.block_number.toLocaleString()}
													</span>
													<a
														href={getBlockExplorerUrl(
															event.block_number,
															explorer_url_base,
															chain_id,
														)}
														target="_blank"
														rel="noopener noreferrer"
														className="text-primary hover:underline"
													>
														<ArrowSquareOut className="size-3" />
													</a>
												</div>
												{event.processed_at ? (
													<Badge variant="outline" className="text-success">
														Processed
													</Badge>
												) : (
													<Badge variant="outline" className="text-warning">
														Pending
													</Badge>
												)}
											</div>
											<div className="flex items-center gap-2">
												<a
													href={getExplorerUrl(
														event.transaction_hash,
														explorer_url_base,
														chain_id,
													)}
													target="_blank"
													rel="noopener noreferrer"
													className="text-sm text-muted-foreground hover:text-foreground flex items-center gap-1"
												>
													<code className="font-mono">
														{formatAddress(event.transaction_hash)}
													</code>
													<ArrowSquareOut className="size-3" />
												</a>
											</div>
										</div>

										<div className="mt-2">{renderEventArgs(event)}</div>

										<div className="text-xs text-muted-foreground">
											{event.block_timestamp && (
												<>
													Timestamp:{" "}
													{new Date(event.block_timestamp).toLocaleString()} |{" "}
												</>
											)}
											Indexed: {new Date(event.created_at).toLocaleString()}
											{event.processed_at && (
												<>
													{" "}
													| Processed:{" "}
													{new Date(event.processed_at).toLocaleString()}
												</>
											)}
										</div>
									</div>
								))}
							</div>

							{/* Pagination */}
							{pagination.total_pages > 1 && (
								<div className="mt-6 flex items-center justify-between border-t border-border pt-4">
									<div className="text-sm text-muted-foreground">
										Showing{" "}
										{(pagination.current_page - 1) * pagination.per_page + 1} to{" "}
										{Math.min(
											pagination.current_page * pagination.per_page,
											pagination.total_count,
										)}{" "}
										of {pagination.total_count} events
									</div>
									<Pagination>
										<PaginationContent>
											<PaginationItem>
												<PaginationPrevious
													render={
														<button
															type="button"
															disabled={pagination.current_page === 1}
														/>
													}
													{...(pagination.current_page === 1
														? {}
														: {
																onClick: () =>
																	handlePageChange(pagination.current_page - 1),
															})}
													aria-disabled={pagination.current_page === 1}
													className={
														pagination.current_page === 1
															? "pointer-events-none opacity-50"
															: ""
													}
												/>
											</PaginationItem>
											{(() => {
												const pages: (number | string)[] = [];
												const current = pagination.current_page;
												const total = pagination.total_pages;

												pages.push(1);
												if (current > 3) pages.push("...");
												for (
													let i = Math.max(2, current - 1);
													i <= Math.min(total - 1, current + 1);
													i++
												) {
													if (!pages.includes(i)) pages.push(i);
												}
												if (current < total - 2) pages.push("...");
												if (total > 1 && !pages.includes(total))
													pages.push(total);

												let ellipsisCount = 0;
												return pages.map((p) => {
													if (p === "...") {
														ellipsisCount++;
														return (
															<PaginationItem key={`ellipsis-${ellipsisCount}`}>
																<PaginationEllipsis />
															</PaginationItem>
														);
													}
													return (
														<PaginationItem key={p}>
															<PaginationLink
																render={<button type="button" />}
																isActive={pagination.current_page === p}
																onClick={() => handlePageChange(p as number)}
															>
																{p}
															</PaginationLink>
														</PaginationItem>
													);
												});
											})()}
											<PaginationItem>
												<PaginationNext
													render={
														<button
															type="button"
															disabled={
																pagination.current_page ===
																pagination.total_pages
															}
														/>
													}
													{...(pagination.current_page ===
													pagination.total_pages
														? {}
														: {
																onClick: () =>
																	handlePageChange(pagination.current_page + 1),
															})}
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
		</>
	);
}

AdminEvents.layout = (page: ReactNode) => <AdminLayout>{page}</AdminLayout>;

export default AdminEvents;
