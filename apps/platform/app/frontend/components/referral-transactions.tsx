import { ArrowSquareOut, Gift, UploadSimple } from "@phosphor-icons/react";
import { useState } from "react";
import {
	Badge,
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
import type { ReferralTransactionsTranslations } from "@/lib/types";

export interface ReferralTransaction {
	id: string;
	type: "reward" | "withdraw";
	amount: number;
	amount_usd: number | null;
	date: string | null;
	tx_hash: string | null;
	status: "completed" | "pending" | "failed";
}

const DEFAULT_PAGE_SIZE = 10;

interface ReferralTransactionsProps {
	transactions: ReferralTransaction[];
	loading?: boolean;
	translations: ReferralTransactionsTranslations;
	pageSize?: number;
	isWalletConnected?: boolean;
}

function ReferralTransactionsSkeleton({
	translations,
}: {
	translations: ReferralTransactionsTranslations;
}) {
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
					{[1, 2, 3].map((i) => (
						<div key={i} className="rounded-lg bg-muted/30 p-4">
							<div className="flex items-center justify-between">
								<div className="flex items-center gap-2">
									<Skeleton className="h-5 w-5 rounded" />
									<div>
										<Skeleton className="h-4 w-16" />
										<Skeleton className="mt-1 h-3 w-20" />
									</div>
								</div>
								<Skeleton className="h-5 w-16" />
							</div>
							<div className="mt-3 flex items-center justify-between">
								<div>
									<Skeleton className="h-4 w-28" />
									<Skeleton className="mt-1 h-3 w-12" />
								</div>
								<Skeleton className="h-3 w-20" />
							</div>
						</div>
					))}
				</div>
				{/* Desktop skeleton */}
				<div className="hidden md:block">
					<div className="mb-3 flex gap-4 border-b border-foreground/5 pb-3">
						{[1, 2, 3, 4, 5].map((i) => (
							<Skeleton key={i} className="h-4 w-20" />
						))}
					</div>
					{[1, 2, 3].map((i) => (
						<div
							key={i}
							className="flex items-center gap-4 border-b border-foreground/5 py-3 last:border-0"
						>
							<div className="flex items-center gap-2">
								<Skeleton className="h-5 w-5 rounded" />
								<Skeleton className="h-4 w-16" />
							</div>
							<Skeleton className="h-4 w-24" />
							<Skeleton className="ml-auto h-4 w-28" />
							<Skeleton className="h-4 w-20" />
							<Skeleton className="h-5 w-16" />
						</div>
					))}
				</div>
			</CardContent>
		</Card>
	);
}

export function ReferralTransactions({
	transactions,
	loading = false,
	translations,
	pageSize,
	isWalletConnected = true,
}: ReferralTransactionsProps) {
	const PAGE_SIZE = pageSize ?? DEFAULT_PAGE_SIZE;
	const [currentPage, setCurrentPage] = useState(1);
	const totalPages = Math.ceil(transactions.length / PAGE_SIZE);
	const paginatedTransactions = transactions.slice(
		(currentPage - 1) * PAGE_SIZE,
		currentPage * PAGE_SIZE,
	);

	if (!isWalletConnected) {
		return <ReferralTransactionsSkeleton translations={translations} />;
	}

	const formatHash = (hash: string) =>
		`${hash.slice(0, 6)}...${hash.slice(-4)}`;

	const getTypeLabel = (type: "reward" | "withdraw") => {
		return type === "reward"
			? translations.types.reward
			: translations.types.withdraw;
	};

	const getStatusLabel = (status: ReferralTransaction["status"]) => {
		switch (status) {
			case "pending":
				return translations.status.pending;
			case "failed":
				return translations.status.failed;
			default:
				return translations.status.completed;
		}
	};

	const getStatusVariant = (status: ReferralTransaction["status"]) => {
		switch (status) {
			case "failed":
				return "error" as const;
			case "pending":
				return "warning" as const;
			default:
				return "success" as const;
		}
	};

	if (loading) {
		return (
			<Card>
				<CardHeader>
					<Heading as="h2" size="sm" weight="medium">
						{translations.title}
					</Heading>
				</CardHeader>
				<CardContent>
					<p className="py-8 text-center text-muted-foreground">
						{translations.loading}
					</p>
				</CardContent>
			</Card>
		);
	}

	if (transactions.length === 0) {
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
				{/* Mobile: Card-based layout */}
				<div className="space-y-3 md:hidden">
					{paginatedTransactions.map((tx) => (
						<div key={tx.id} className="rounded-lg bg-muted/30 p-4">
							<div className="flex items-center justify-between">
								<div className="flex items-center gap-2">
									{tx.type === "reward" ? (
										<Gift className="size-5 text-success" weight="duotone" />
									) : (
										<UploadSimple
											className="size-5 text-muted-foreground"
											weight="duotone"
										/>
									)}
									<div>
										<span className="font-medium">{getTypeLabel(tx.type)}</span>
										<p className="text-xs text-muted-foreground">
											{tx.date
												? new Date(tx.date).toLocaleDateString("en-US", {
														month: "short",
														day: "numeric",
														year: "numeric",
													})
												: "—"}
										</p>
									</div>
								</div>
								<Badge variant={getStatusVariant(tx.status)}>
									{getStatusLabel(tx.status)}
								</Badge>
							</div>
							<div className="mt-3 flex items-center justify-between">
								<div>
									<p className="font-mono tabular-nums">
										<span
											className={
												tx.type === "reward"
													? "text-success"
													: "text-foreground"
											}
										>
											{tx.type === "reward" ? "+" : "-"}
											{tx.amount.toFixed(8)} wBTC
										</span>
									</p>
									<p className="text-xs text-muted-foreground">
										{tx.amount_usd != null
											? `$${tx.amount_usd.toFixed(2)}`
											: "—"}
									</p>
								</div>
								{tx.tx_hash ? (
									<a
										href={`https://etherscan.io/tx/${tx.tx_hash}`}
										target="_blank"
										rel="noopener noreferrer"
										className="flex items-center gap-1 text-xs text-primary hover:underline"
									>
										<span className="font-mono">{formatHash(tx.tx_hash)}</span>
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
								<TableHead>{translations.columns.type}</TableHead>
								<TableHead>{translations.columns.date}</TableHead>
								<TableHead className="text-right">
									{translations.columns.amount}
								</TableHead>
								<TableHead className="text-right">
									{translations.columns.transaction}
								</TableHead>
								<TableHead className="text-right">
									{translations.columns.status}
								</TableHead>
							</TableRow>
						</TableHeader>
						<TableBody>
							{paginatedTransactions.map((tx) => (
								<TableRow key={tx.id}>
									<TableCell>
										<div className="flex items-center gap-2">
											{tx.type === "reward" ? (
												<Gift
													className="size-5 text-success"
													weight="duotone"
												/>
											) : (
												<UploadSimple
													className="size-5 text-muted-foreground"
													weight="duotone"
												/>
											)}
											<span className="font-medium">
												{getTypeLabel(tx.type)}
											</span>
										</div>
									</TableCell>
									<TableCell className="text-muted-foreground">
										{tx.date
											? new Date(tx.date).toLocaleDateString("en-US", {
													month: "short",
													day: "numeric",
													year: "numeric",
												})
											: "—"}
									</TableCell>
									<TableCell className="text-right">
										<div className="font-mono tabular-nums">
											<span
												className={
													tx.type === "reward"
														? "text-success"
														: "text-foreground"
												}
											>
												{tx.type === "reward" ? "+" : "-"}
												{tx.amount.toFixed(8)} wBTC
											</span>
										</div>
										<div className="text-xs text-muted-foreground">
											{tx.amount_usd != null
												? `$${tx.amount_usd.toFixed(2)}`
												: "—"}
										</div>
									</TableCell>
									<TableCell className="text-right">
										{tx.tx_hash ? (
											<a
												href={`https://etherscan.io/tx/${tx.tx_hash}`}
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
									<TableCell className="text-right">
										<Badge variant={getStatusVariant(tx.status)}>
											{getStatusLabel(tx.status)}
										</Badge>
									</TableCell>
								</TableRow>
							))}
						</TableBody>
					</Table>
				</div>

				{totalPages > 1 && (
					<div className="mt-4">
						<Pagination>
							<PaginationContent>
								<PaginationItem>
									<PaginationPrevious
										render={<button type="button" />}
										onClick={() => setCurrentPage((p) => Math.max(1, p - 1))}
										aria-disabled={currentPage <= 1}
									/>
								</PaginationItem>
								{(() => {
									const maxVisible = 5;
									const pages: (number | string)[] = [];
									if (totalPages <= maxVisible + 2) {
										for (let i = 1; i <= totalPages; i++) pages.push(i);
									} else {
										pages.push(1);
										const start = Math.max(2, currentPage - 1);
										const end = Math.min(totalPages - 1, currentPage + 1);
										if (start > 2) pages.push("ellipsis-start");
										for (let i = start; i <= end; i++) pages.push(i);
										if (end < totalPages - 1) pages.push("ellipsis-end");
										pages.push(totalPages);
									}
									return pages.map((page) =>
										typeof page === "string" ? (
											<PaginationItem key={page}>
												<PaginationEllipsis />
											</PaginationItem>
										) : (
											<PaginationItem key={page}>
												<PaginationLink
													render={<button type="button" />}
													isActive={page === currentPage}
													onClick={() => setCurrentPage(page)}
												>
													{page}
												</PaginationLink>
											</PaginationItem>
										),
									);
								})()}
								<PaginationItem>
									<PaginationNext
										render={<button type="button" />}
										onClick={() =>
											setCurrentPage((p) => Math.min(totalPages, p + 1))
										}
										aria-disabled={currentPage >= totalPages}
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
