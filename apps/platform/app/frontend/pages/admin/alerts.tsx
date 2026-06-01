"use client";

import { Head, router, usePage } from "@inertiajs/react";
import { ArrowSquareOut } from "@phosphor-icons/react";
import type { ReactNode } from "react";
import {
	Badge,
	Card,
	CardContent,
	CardHeader,
	CardTitle,
	Pagination,
	PaginationContent,
	PaginationItem,
	PaginationNext,
	PaginationPrevious,
} from "ui";
import AdminLayout from "@/layouts/admin-layout";
import { getExplorerUrl } from "@/lib/explorer-urls";

interface AlertDeliveryData {
	id: number;
	alert_type: string;
	channel: string | null;
	status: string;
	error_message: string | null;
	delivered_at: string | null;
	created_at: string;
	telegram_chat_id: string | null;
	user: {
		id: number;
		email: string;
		name: string | null;
	} | null;
	contract_event: {
		id: number;
		transaction_hash: string;
	} | null;
}

interface PaginationMeta {
	current_page: number;
	total_pages: number;
	total_count: number;
	per_page: number;
}

interface PageProps {
	alert_deliveries: AlertDeliveryData[];
	pagination: PaginationMeta;
	explorer_url_base: string;
	chain_id: string;
	[key: string]: unknown;
}

function alertDeliveryStatusVariant(status: string) {
	switch (status) {
		case "delivered":
			return "success";
		case "pending":
			return "warning";
		case "error":
			return "destructive";
		default:
			return "outline";
	}
}

function AdminAlerts() {
	const { alert_deliveries, pagination, explorer_url_base, chain_id } =
		usePage<PageProps>().props;

	const handlePageChange = (pageNum: number) => {
		router.get(
			"/admin/alerts",
			{ page: pageNum },
			{
				preserveState: true,
				preserveScroll: true,
			},
		);
	};

	return (
		<>
			<Head title="Admin - Alerts" />

			<Card>
				<CardHeader>
					<div className="flex items-center justify-between gap-2">
						<CardTitle>Alert Deliveries</CardTitle>
						<Badge variant="secondary">{pagination.total_count} total</Badge>
					</div>
				</CardHeader>
				<CardContent>
					{alert_deliveries.length === 0 ? (
						<p className="text-muted-foreground text-sm">
							No alert deliveries yet.
						</p>
					) : (
						<>
							<div className="overflow-x-auto">
								<table className="w-full">
									<thead>
										<tr className="border-b">
											<th className="px-3 py-2 text-left font-medium text-sm">
												Created
											</th>
											<th className="px-3 py-2 text-left font-medium text-sm">
												Type
											</th>
											<th className="px-3 py-2 text-left font-medium text-sm">
												Status
											</th>
											<th className="px-3 py-2 text-left font-medium text-sm">
												Target
											</th>
											<th className="px-3 py-2 text-left font-medium text-sm">
												Channel
											</th>
											<th className="px-3 py-2 text-left font-medium text-sm">
												Tx
											</th>
											<th className="px-3 py-2 text-left font-medium text-sm">
												Error
											</th>
										</tr>
									</thead>
									<tbody>
										{alert_deliveries.map((delivery) => (
											<tr
												className="border-b last:border-b-0"
												key={delivery.id}
											>
												<td className="px-3 py-2 text-sm">
													{new Date(delivery.created_at).toLocaleString()}
												</td>
												<td className="px-3 py-2 text-sm">
													<code>{delivery.alert_type}</code>
												</td>
												<td className="px-3 py-2 text-sm">
													<Badge
														variant={alertDeliveryStatusVariant(
															delivery.status,
														)}
													>
														{delivery.status}
													</Badge>
												</td>
												<td className="px-3 py-2 text-sm">
													{delivery.user?.email ||
														delivery.telegram_chat_id ||
														"-"}
												</td>
												<td className="px-3 py-2 text-sm">
													{delivery.channel || "-"}
												</td>
												<td className="px-3 py-2 text-sm">
													{delivery.contract_event?.transaction_hash ? (
														<a
															className="inline-flex items-center gap-1 text-primary hover:underline"
															href={getExplorerUrl(
																delivery.contract_event.transaction_hash,
																explorer_url_base,
																chain_id,
															)}
															rel="noopener noreferrer"
															target="_blank"
														>
															<code className="text-xs">
																{delivery.contract_event.transaction_hash}
															</code>
															<ArrowSquareOut className="size-3" />
														</a>
													) : (
														"-"
													)}
												</td>
												<td className="px-3 py-2 text-sm">
													{delivery.error_message ? (
														<span className="text-destructive">
															{delivery.error_message}
														</span>
													) : (
														<span className="text-muted-foreground">-</span>
													)}
												</td>
											</tr>
										))}
									</tbody>
								</table>
							</div>

							{pagination.total_pages > 1 && (
								<div className="mt-4 flex items-center justify-between gap-2">
									<p className="text-muted-foreground text-sm">
										{(pagination.current_page - 1) * pagination.per_page + 1} -{" "}
										{Math.min(
											pagination.current_page * pagination.per_page,
											pagination.total_count,
										)}{" "}
										of {pagination.total_count}
									</p>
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
		</>
	);
}

AdminAlerts.layout = (page: ReactNode) => <AdminLayout>{page}</AdminLayout>;

export default AdminAlerts;
