"use client";

import { Head, Link, router, usePage } from "@inertiajs/react";
import { ArrowSquareOut, MagnifyingGlass } from "@phosphor-icons/react";
import { type ReactNode, useEffect, useRef, useState } from "react";
import {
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
} from "ui";
import AdminLayout from "@/layouts/admin-layout";
import { getAddressExplorerUrl } from "@/lib/explorer-urls";

interface Wallet {
	id: number;
	address: string;
	referral_code: string;
	first_connected_at: string | null;
	created_at: string;
}

interface PaginationMeta {
	current_page: number;
	total_pages: number;
	total_count: number;
	per_page: number;
}

interface PageProps {
	wallets: Wallet[];
	pagination: PaginationMeta;
	search: string;
	explorer_url_base: string;
	chain_id: string;
	[key: string]: unknown;
}

function AdminWallets() {
	const page = usePage<PageProps>();
	const {
		wallets,
		pagination,
		search: initialSearch,
		explorer_url_base,
		chain_id,
	} = page.props;
	const [searchQuery, setSearchQuery] = useState(initialSearch);
	const searchInputRef = useRef<HTMLInputElement>(null);

	// Sync searchQuery with initialSearch when it changes from server (e.g., after navigation)
	useEffect(() => {
		setSearchQuery(initialSearch);
	}, [initialSearch]);

	const handleSearch = () => {
		router.get(
			"/admin/wallets",
			{
				search: searchQuery || undefined,
				page: 1, // Reset to first page on search
			},
			{
				preserveState: true,
				preserveScroll: true,
			},
		);
	};

	const handleKeyDown = (e: React.KeyboardEvent<HTMLInputElement>) => {
		if (e.key === "Enter") {
			e.preventDefault();
			e.stopPropagation();
			handleSearch();
		}
	};

	const handlePageChange = (pageNum: number) => {
		router.get(
			"/admin/wallets",
			{
				search: searchQuery || undefined,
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
			<Head title="Admin - Wallets" />

			<Card>
				<CardHeader>
					<div className="flex items-center justify-between">
						<CardTitle>All Wallets</CardTitle>
						<div className="relative w-full max-w-md">
							<MagnifyingGlass className="absolute left-3 top-1/2 size-4 -translate-y-1/2 text-muted-foreground" />
							<Input
								ref={searchInputRef}
								type="text"
								placeholder="Search by address or referral code... (Press Enter)"
								value={searchQuery}
								onChange={(e) => setSearchQuery(e.target.value)}
								onKeyDown={handleKeyDown}
								className="pl-9"
							/>
						</div>
					</div>
				</CardHeader>
				<CardContent>
					{wallets.length === 0 ? (
						<p className="text-muted-foreground text-center py-8">
							{searchQuery
								? "No wallets found matching your search"
								: "No wallets found"}
						</p>
					) : (
						<>
							<div className="overflow-x-auto">
								<table className="w-full">
									<thead>
										<tr className="border-b">
											<th className="text-left py-3 px-4 font-semibold text-sm">
												Address
											</th>
											<th className="text-left py-3 px-4 font-semibold text-sm">
												Referral Code
											</th>
											<th className="text-left py-3 px-4 font-semibold text-sm">
												First Connected
											</th>
											<th className="text-left py-3 px-4 font-semibold text-sm">
												Created
											</th>
										</tr>
									</thead>
									<tbody>
										{wallets.map((wallet) => (
											<tr
												key={wallet.id}
												className="border-b last:border-b-0 hover:bg-card-hover transition-colors"
											>
												<td className="py-3 px-4">
													<div className="flex items-center gap-2">
														<Link
															href={`/admin/wallets/${wallet.id}`}
															className="hover:underline"
														>
															<code className="text-sm font-mono">
																{wallet.address}
															</code>
														</Link>
														<a
															href={getAddressExplorerUrl(
																wallet.address,
																explorer_url_base,
																chain_id,
															)}
															target="_blank"
															rel="noopener noreferrer"
															className="text-primary hover:underline"
															onClick={(e) => e.stopPropagation()}
														>
															<ArrowSquareOut className="size-3" />
														</a>
													</div>
												</td>
												<td className="py-3 px-4">
													<code className="text-sm font-mono">
														{wallet.referral_code}
													</code>
												</td>
												<td className="py-3 px-4">
													{wallet.first_connected_at ? (
														<span className="text-sm text-muted-foreground">
															{new Date(
																wallet.first_connected_at,
															).toLocaleDateString()}
														</span>
													) : (
														<span className="text-sm text-muted-foreground">
															—
														</span>
													)}
												</td>
												<td className="py-3 px-4 text-sm text-muted-foreground">
													{new Date(wallet.created_at).toLocaleDateString()}
												</td>
											</tr>
										))}
									</tbody>
								</table>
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
										of {pagination.total_count} wallets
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
		</>
	);
}

AdminWallets.layout = (page: ReactNode) => <AdminLayout>{page}</AdminLayout>;

export default AdminWallets;
