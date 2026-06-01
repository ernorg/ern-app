"use client";

import { Head, Link, router, usePage } from "@inertiajs/react";
import type { ReactNode } from "react";
import {
	Card,
	CardContent,
	CardHeader,
	CardTitle,
	Pagination,
	PaginationContent,
	PaginationEllipsis,
	PaginationItem,
	PaginationLink,
	PaginationNext,
	PaginationPrevious,
} from "ui";
import AdminLayout from "@/layouts/admin-layout";

interface Wallet {
	id: number;
	address: string;
}

interface Referral {
	id: number;
	referral_code: string;
	locked: boolean;
	expired_at: string | null;
	created_at: string;
	wallet: Wallet;
	referred_by_wallet: Wallet | null;
}

interface PaginationMeta {
	current_page: number;
	total_pages: number;
	total_count: number;
	per_page: number;
}

interface PageProps {
	referrals: Referral[];
	pagination: PaginationMeta;
	[key: string]: unknown;
}

function AdminReferrals() {
	const page = usePage<PageProps>();
	const { referrals, pagination } = page.props;

	const handlePageChange = (pageNum: number) => {
		router.get(
			"/admin/referrals",
			{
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
			<Head title="Admin - Referrals" />

			<Card>
				<CardHeader>
					<CardTitle>All Referrals</CardTitle>
				</CardHeader>
				<CardContent>
					{referrals.length === 0 ? (
						<p className="text-muted-foreground text-center py-8">
							No referrals found
						</p>
					) : (
						<>
							<div className="overflow-x-auto">
								<table className="w-full">
									<thead>
										<tr className="border-b">
											<th className="text-left py-3 px-4 font-semibold text-sm">
												Wallet
											</th>
											<th className="text-left py-3 px-4 font-semibold text-sm">
												Referral Code
											</th>
											<th className="text-left py-3 px-4 font-semibold text-sm">
												Referred By
											</th>
											<th className="text-left py-3 px-4 font-semibold text-sm">
												Locked
											</th>
											<th className="text-left py-3 px-4 font-semibold text-sm">
												Expires
											</th>
											<th className="text-left py-3 px-4 font-semibold text-sm">
												Created
											</th>
										</tr>
									</thead>
									<tbody>
										{referrals.map((referral) => (
											<tr
												key={referral.id}
												className="border-b last:border-b-0 hover:bg-card-hover transition-colors"
											>
												<td className="py-3 px-4">
													<Link
														href={`/admin/wallets/${referral.wallet.id}`}
														className="hover:underline"
													>
														<code className="text-sm font-mono">
															{referral.wallet.address}
														</code>
													</Link>
												</td>
												<td className="py-3 px-4">
													<code className="text-sm font-mono">
														{referral.referral_code}
													</code>
												</td>
												<td className="py-3 px-4">
													{referral.referred_by_wallet ? (
														<Link
															href={`/admin/wallets/${referral.referred_by_wallet.id}`}
															className="hover:underline"
														>
															<code className="text-sm font-mono">
																{referral.referred_by_wallet.address.slice(
																	0,
																	6,
																)}
																...
																{referral.referred_by_wallet.address.slice(-4)}
															</code>
														</Link>
													) : (
														<span className="text-muted-foreground text-sm">
															—
														</span>
													)}
												</td>
												<td className="py-3 px-4">
													{referral.locked ? (
														<span className="inline-flex items-center rounded-full bg-success/10 px-2 py-1 text-xs font-medium text-success">
															Yes
														</span>
													) : (
														<span className="inline-flex items-center rounded-full bg-muted px-2 py-1 text-xs font-medium text-muted-foreground">
															No
														</span>
													)}
												</td>
												<td className="py-3 px-4 text-sm text-muted-foreground">
													{referral.expired_at
														? new Date(referral.expired_at).toLocaleDateString()
														: "—"}
												</td>
												<td className="py-3 px-4 text-sm text-muted-foreground">
													{new Date(referral.created_at).toLocaleString()}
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
										of {pagination.total_count} referrals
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

AdminReferrals.layout = (page: ReactNode) => <AdminLayout>{page}</AdminLayout>;

export default AdminReferrals;
