import { usePage } from "@inertiajs/react";
import {
	ArrowSquareOut,
	PiggyBank,
	UploadSimple,
	Vault,
} from "@phosphor-icons/react";
import { useEffect, useRef, useState } from "react";
import {
	Card,
	CardContent,
	CardHeader,
	Heading,
	Pagination,
	PaginationContent,
	PaginationEllipsis,
	PaginationItem,
	PaginationLink,
	PaginationNext,
	PaginationPrevious,
	Skeleton,
	Table,
	TableBody,
	TableCell,
	TableHead,
	TableHeader,
	TableRow,
} from "ui";
import type { Address } from "viem";
import { useWallet } from "@/components/wallet-context";
import { getExplorerUrl } from "@/lib/explorer-urls";
import { useTransactionHistoryBackend } from "@/lib/hooks/use-transaction-history-backend";
import type { TransactionHistoryTranslations } from "@/lib/types";

export interface DashboardTransaction {
	id: string;
	type: "deposit" | "withdraw" | "yield_claimed";
	amount: number;
	fee: number | null;
	asset: string;
	amount_usd: number | null;
	date: string | null;
	tx_hash: string | null;
}

export interface OptimisticTransaction {
	type: "deposit" | "withdraw" | "yield_claimed";
	amount: number;
	asset: string;
	txHash: string;
	/** Secondary claim transaction triggered by this deposit/withdraw */
	claimTransaction?: {
		amount: number;
		asset: string;
	};
}

interface TransactionHistoryProps {
	translations: TransactionHistoryTranslations;
	locale?: string;
	/** Number of transactions per page - configured via Config model (tx_history_page_size) */
	pageSize: number;
	optimisticTransaction?: OptimisticTransaction | null;
	/** When set, only transactions involving this vault contract */
	contractAddress?: string;
}

export function TransactionHistory({
	translations,
	locale,
	pageSize,
	optimisticTransaction,
	contractAddress,
}: TransactionHistoryProps) {
	const dateLocale =
		locale ??
		(typeof navigator !== "undefined" ? navigator.language : undefined);
	const { wallet } = useWallet();
	const { explorer_url_base } = usePage<{ explorer_url_base: string }>().props;
	const walletAddress = wallet?.address as Address | undefined;

	const [currentPage, setCurrentPage] = useState(1);
	const [showOptimistic, setShowOptimistic] = useState(false);
	const prevOptimisticRef = useRef<OptimisticTransaction | null>(null);

	const {
		transactions,
		loading,
		loadingMore,
		hasMoreToScan,
		totalCount,
		newTxIds,
		fetchTransactions,
		loadPage,
		setTransactions,
		setHasMoreToScan,
	} = useTransactionHistoryBackend({
		address: walletAddress,
		pageSize: pageSize,
		contractAddress,
	});

	// Handle new optimistic transaction: go to page 1 and show it immediately
	useEffect(() => {
		if (
			optimisticTransaction &&
			optimisticTransaction !== prevOptimisticRef.current
		) {
			prevOptimisticRef.current = optimisticTransaction;
			setShowOptimistic(true);
			setCurrentPage(1);
		}
	}, [optimisticTransaction]);

	// Clear transactions when wallet disconnects
	useEffect(() => {
		if (!walletAddress) {
			setTransactions([]);
			setCurrentPage(1);
			setHasMoreToScan(false);
			setShowOptimistic(false);
			return;
		}
	}, [walletAddress, setTransactions, setHasMoreToScan]);

	useEffect(() => {
		if (!walletAddress) return;
		void fetchTransactions();
	}, [walletAddress, fetchTransactions]);

	const formatHash = (hash: string) =>
		`${hash.slice(0, 6)}...${hash.slice(-4)}`;

	const getTypeLabel = (type: DashboardTransaction["type"]) => {
		switch (type) {
			case "deposit":
				return translations.types.deposit;
			case "withdraw":
				return translations.types.withdraw;
			case "yield_claimed":
				return translations.types.yield_claimed;
		}
	};

	const getTypeIcon = (type: DashboardTransaction["type"]) => {
		switch (type) {
			case "deposit":
				return <Vault className="size-5 text-success" weight="duotone" />;
			case "withdraw":
				return (
					<UploadSimple
						className="size-5 text-muted-foreground"
						weight="duotone"
					/>
				);
			case "yield_claimed":
				return <PiggyBank className="size-5 text-primary" weight="duotone" />;
		}
	};

	const getAmountColor = (type: DashboardTransaction["type"]) => {
		switch (type) {
			case "yield_claimed":
				return "text-success";
			default:
				return "text-foreground";
		}
	};

	const getAmountPrefix = (type: DashboardTransaction["type"]) => {
		switch (type) {
			case "yield_claimed":
				return "+";
			default:
				return "";
		}
	};

	const formatAmount = (tx: DashboardTransaction) => {
		const decimals = tx.asset === "wBTC" ? 8 : 2;
		return `${tx.amount.toFixed(decimals)} ${tx.asset}`;
	};

	const formatFee = (tx: DashboardTransaction) => {
		if (tx.fee == null || tx.fee === 0) return null;
		const decimals = tx.asset === "wBTC" ? 8 : 2;
		return `${tx.fee.toFixed(decimals)} ${tx.asset} ${translations.fee ?? "fee"}`;
	};

	// Build optimistic transaction(s) if we should show them
	// When a deposit/withdraw also triggers a claim, we show both transactions
	const optimisticTxs: DashboardTransaction[] = [];
	if (showOptimistic && optimisticTransaction && currentPage === 1) {
		// Primary transaction (deposit/withdraw/claim)
		optimisticTxs.push({
			id: `optimistic-${optimisticTransaction.txHash}`,
			type: optimisticTransaction.type,
			amount: optimisticTransaction.amount,
			fee: null,
			asset: optimisticTransaction.asset,
			amount_usd: null,
			date: new Date().toISOString(),
			tx_hash: optimisticTransaction.txHash,
		});

		// Secondary claim transaction (if a deposit/withdraw also triggered a claim)
		if (optimisticTransaction.claimTransaction) {
			optimisticTxs.push({
				id: `optimistic-claim-${optimisticTransaction.txHash}`,
				type: "yield_claimed",
				amount: optimisticTransaction.claimTransaction.amount,
				fee: null,
				asset: optimisticTransaction.claimTransaction.asset,
				amount_usd: null,
				date: new Date().toISOString(),
				tx_hash: optimisticTransaction.txHash,
			});
		}
	}

	// Pagination calculations
	// Use totalCount from backend, fallback to loaded transactions length
	const knownTotal = totalCount ?? transactions.length;
	const totalPages = Math.max(1, Math.ceil(knownTotal / pageSize));
	// On page 1, show pageSize items from backend (+ optimistic if present)
	// On other pages, show pageSize items
	const baseVisibleTransactions = transactions.slice(0, pageSize);
	// Prepend optimistic transactions if on page 1
	const visibleTransactions =
		optimisticTxs.length > 0
			? [...optimisticTxs, ...baseVisibleTransactions]
			: baseVisibleTransactions;

	// Can go to next page if there are more pages OR more to fetch
	const canGoNext =
		currentPage < totalPages || (totalCount === null && hasMoreToScan);
	const canGoPrevious = currentPage > 1;

	if (!walletAddress || loading) {
		return (
			<Card>
				<CardHeader>
					<Heading as="h2" size="sm" weight="medium">
						{translations.title}
					</Heading>
				</CardHeader>
				<CardContent>
					{/* Mobile skeleton */}
					<div className="space-y-3 md:hidden">
						{["m-sk-0", "m-sk-1", "m-sk-2"].map((key) => (
							<div key={key} className="rounded-lg bg-muted/30 p-4">
								<div className="flex items-center gap-2">
									<Skeleton className="h-5 w-5 rounded" />
									<div className="space-y-1.5">
										<Skeleton className="h-4 w-20" />
										<Skeleton className="h-3 w-24" />
									</div>
								</div>
								<div className="mt-3 flex items-center justify-between">
									<div className="space-y-1.5">
										<Skeleton className="h-4 w-28" />
										<Skeleton className="h-3 w-16" />
									</div>
									<Skeleton className="h-3 w-24" />
								</div>
							</div>
						))}
					</div>
					{/* Desktop skeleton */}
					<div className="hidden md:block">
						<div className="flex border-b border-foreground/5 pb-3">
							<Skeleton className="h-4 w-16" />
							<Skeleton className="ml-auto h-4 w-20" />
							<Skeleton className="ml-auto h-4 w-24" />
							<Skeleton className="ml-auto h-4 w-24" />
						</div>
						{["d-sk-0", "d-sk-1", "d-sk-2"].map((key) => (
							<div
								key={key}
								className="flex items-center border-b border-foreground/5 py-3 last:border-0"
							>
								<div className="flex items-center gap-2">
									<Skeleton className="h-5 w-5 rounded" />
									<Skeleton className="h-4 w-16" />
								</div>
								<Skeleton className="ml-auto h-4 w-24" />
								<Skeleton className="ml-auto h-4 w-28" />
								<Skeleton className="ml-auto h-4 w-24" />
							</div>
						))}
					</div>
				</CardContent>
			</Card>
		);
	}

	// Show empty state only if no transactions AND no optimistic transactions
	if (transactions.length === 0 && optimisticTxs.length === 0) {
		return (
			<Card>
				<CardHeader>
					<Heading as="h2" size="sm" weight="medium">
						{translations.title}
					</Heading>
				</CardHeader>
				<CardContent>
					<p className="py-8 text-center text-muted-foreground">
						{translations.empty_state}
					</p>
				</CardContent>
			</Card>
		);
	}

	return (
		<Card>
			<CardHeader>
				<Heading as="h2" size="sm" weight="medium">
					{translations.title}
				</Heading>
			</CardHeader>
			<CardContent>
				{/* Transaction list - translucent while loading more */}
				<div
					className={`transition-opacity duration-200 ${loadingMore ? "pointer-events-none opacity-50" : "opacity-100"}`}
				>
					{/* Mobile: Card-based layout */}
					<div className="space-y-3 md:hidden">
						{visibleTransactions.map((tx) => (
							<div
								key={tx.id}
								className={`rounded-lg bg-muted/30 p-4 transition-colors duration-500 ${
									newTxIds.has(tx.id) || tx.id.startsWith("optimistic-")
										? "animate-in fade-in slide-in-from-top-1 duration-700 ease-out fill-mode-both bg-primary/5"
										: ""
								}`}
							>
								<div className="flex items-center justify-between">
									<div className="flex items-center gap-2">
										{getTypeIcon(tx.type)}
										<div>
											<span className="font-medium">
												{getTypeLabel(tx.type)}
											</span>
											<p className="text-xs text-muted-foreground">
												{tx.date
													? new Date(tx.date).toLocaleString(dateLocale, {
															month: "short",
															day: "numeric",
															year: "numeric",
															hour: "numeric",
															minute: "2-digit",
														})
													: "—"}
											</p>
										</div>
									</div>
								</div>
								<div className="mt-3 flex items-center justify-between">
									<div>
										<p className="font-mono tabular-nums">
											<span className={getAmountColor(tx.type)}>
												{getAmountPrefix(tx.type)}
												{formatAmount(tx)}
											</span>
										</p>
										{tx.type === "yield_claimed" &&
											tx.asset === "wBTC" &&
											tx.amount_usd != null && (
												<p className="text-xs text-muted-foreground">
													${tx.amount_usd.toFixed(2)}
												</p>
											)}
										{tx.type === "withdraw" && formatFee(tx) && (
											<p className="text-xs text-muted-foreground">
												{formatFee(tx)}
											</p>
										)}
									</div>
									{tx.tx_hash ? (
										<a
											href={getExplorerUrl(tx.tx_hash, explorer_url_base)}
											target="_blank"
											rel="noopener noreferrer"
											className="flex items-center gap-1 text-xs text-primary hover:underline"
										>
											<span className="font-mono">
												{formatHash(tx.tx_hash)}
											</span>
											<ArrowSquareOut className="size-3" />
										</a>
									) : (
										<span className="text-xs text-muted-foreground">—</span>
									)}
								</div>
							</div>
						))}
					</div>

					{/* Desktop: Table layout */}
					<div className="hidden md:block">
						<Table>
							<TableHeader>
								<TableRow>
									<TableHead className="w-[20%]">
										{translations.columns.type}
									</TableHead>
									<TableHead className="w-[35%]">
										{translations.columns.date}
									</TableHead>
									<TableHead className="w-[25%] text-right">
										{translations.columns.amount}
									</TableHead>
									<TableHead className="w-[20%] text-right">
										{translations.columns.transaction}
									</TableHead>
								</TableRow>
							</TableHeader>
							<TableBody>
								{visibleTransactions.map((tx) => (
									<TableRow
										key={tx.id}
										className={`h-14 ${
											newTxIds.has(tx.id) || tx.id.startsWith("optimistic-")
												? "animate-in fade-in duration-700 ease-out fill-mode-both bg-primary/5"
												: ""
										}`}
									>
										<TableCell>
											<div className="flex items-center gap-2">
												{getTypeIcon(tx.type)}
												<span className="font-medium">
													{getTypeLabel(tx.type)}
												</span>
											</div>
										</TableCell>
										<TableCell className="text-muted-foreground">
											{tx.date
												? new Date(tx.date).toLocaleString(dateLocale, {
														month: "short",
														day: "numeric",
														year: "numeric",
														hour: "numeric",
														minute: "2-digit",
													})
												: "—"}
										</TableCell>
										<TableCell className="text-right">
											<div className="font-mono tabular-nums">
												<span className={getAmountColor(tx.type)}>
													{getAmountPrefix(tx.type)}
													{formatAmount(tx)}
												</span>
											</div>
											{tx.type === "yield_claimed" &&
												tx.asset === "wBTC" &&
												tx.amount_usd != null && (
													<div className="text-xs text-muted-foreground">
														${tx.amount_usd.toFixed(2)}
													</div>
												)}
											{tx.type === "withdraw" && formatFee(tx) && (
												<div className="text-xs text-muted-foreground">
													{formatFee(tx)}
												</div>
											)}
										</TableCell>
										<TableCell className="text-right">
											{tx.tx_hash ? (
												<a
													href={getExplorerUrl(tx.tx_hash, explorer_url_base)}
													target="_blank"
													rel="noopener noreferrer"
													className="font-mono text-xs text-primary hover:underline"
												>
													{formatHash(tx.tx_hash)}
												</a>
											) : (
												<span className="text-xs text-muted-foreground">—</span>
											)}
										</TableCell>
									</TableRow>
								))}
							</TableBody>
						</Table>
					</div>
				</div>

				{/* Pagination controls */}
				{(canGoPrevious || canGoNext) && (
					<div className="mt-4">
						<Pagination>
							<PaginationContent>
								<PaginationItem>
									<PaginationPrevious
										render={<button type="button" />}
										onClick={async () => {
											const prevPage = currentPage - 1;
											await loadPage(prevPage);
											setCurrentPage(prevPage);
										}}
										aria-disabled={!canGoPrevious || loadingMore}
									/>
								</PaginationItem>
								{/* Mobile: consecutive pages centered on current */}
								{(() => {
									const maxVisible = 3;
									const sideCount = Math.floor((maxVisible - 1) / 2);
									let start = Math.max(1, currentPage - sideCount);
									const end = Math.min(totalPages, start + maxVisible - 1);
									start = Math.max(1, end - maxVisible + 1);

									const pages: number[] = [];
									for (let i = start; i <= end; i++) pages.push(i);

									return pages.map((page) => (
										<PaginationItem
											key={`mobile-${page}`}
											className="md:hidden"
										>
											<PaginationLink
												render={<button type="button" />}
												isActive={page === currentPage}
												onClick={async () => {
													await loadPage(page);
													setCurrentPage(page);
												}}
											>
												{page}
											</PaginationLink>
										</PaginationItem>
									));
								})()}
								{/* Desktop: first/last page with ellipsis */}
								{(() => {
									const maxVisible = 6;
									const pages: (number | "ellipsis-start" | "ellipsis-end")[] =
										[];

									if (totalPages <= maxVisible) {
										for (let i = 1; i <= totalPages; i++) pages.push(i);
									} else {
										const sideCount = Math.floor((maxVisible - 1) / 2);
										let start = Math.max(1, currentPage - sideCount);
										let end = Math.min(totalPages, currentPage + sideCount);

										if (currentPage <= sideCount + 1) {
											end = Math.min(totalPages, maxVisible - 1);
										} else if (currentPage >= totalPages - sideCount) {
											start = Math.max(1, totalPages - maxVisible + 2);
										}

										pages.push(1);
										if (start > 2) pages.push("ellipsis-start");

										for (
											let i = Math.max(2, start);
											i <= Math.min(totalPages - 1, end);
											i++
										) {
											pages.push(i);
										}

										if (totalPages > 1) {
											if (end < totalPages - 1) pages.push("ellipsis-end");
											pages.push(totalPages);
										}
									}

									return pages.map((page) => {
										if (page === "ellipsis-start" || page === "ellipsis-end") {
											return (
												<PaginationItem key={page} className="hidden md:flex">
													<PaginationEllipsis />
												</PaginationItem>
											);
										}
										return (
											<PaginationItem
												key={`desktop-${page}`}
												className="hidden md:flex"
											>
												<PaginationLink
													render={<button type="button" />}
													isActive={page === currentPage}
													onClick={async () => {
														await loadPage(page);
														setCurrentPage(page);
													}}
												>
													{page}
												</PaginationLink>
											</PaginationItem>
										);
									});
								})()}
								{/* Show ellipsis only when total is unknown and more data might exist */}
								{totalCount === null &&
									hasMoreToScan &&
									currentPage === totalPages && (
										<PaginationItem>
											<PaginationEllipsis />
										</PaginationItem>
									)}
								<PaginationItem>
									<PaginationNext
										render={<button type="button" />}
										onClick={async () => {
											const nextPage = currentPage + 1;
											await loadPage(nextPage);
											setCurrentPage(nextPage);
										}}
										aria-disabled={!canGoNext || loadingMore}
									/>
								</PaginationItem>
							</PaginationContent>
						</Pagination>
					</div>
				)}
			</CardContent>
		</Card>
	);
}
