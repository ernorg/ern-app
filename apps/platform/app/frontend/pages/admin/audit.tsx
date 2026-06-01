"use client";

import { Head, Link, router, usePage } from "@inertiajs/react";
import { MagnifyingGlass, X } from "@phosphor-icons/react";
import { type ReactNode, useState } from "react";
import {
	Badge,
	Button,
	Card,
	CardContent,
	CardHeader,
	CardTitle,
	Input,
	Label,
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

interface Version {
	id: string;
	item_type: string;
	item_id: string;
	event: string;
	whodunnit: string | null;
	whodunnit_user_id: number | null;
	object_changes: string | null;
	created_at: string;
}

interface PaginationMeta {
	current_page: number;
	total_pages: number;
	total_count: number;
	per_page: number;
}

interface Filters {
	item_type: string | null;
	item_id: string | null;
}

interface PageProps {
	versions: Version[];
	pagination: PaginationMeta;
	filters: Filters;
	item_types: string[];
	[key: string]: unknown;
}

function parseObjectChanges(
	objectChanges: string | null,
): Record<string, [string, string]> | null {
	if (!objectChanges) return null;
	try {
		return JSON.parse(objectChanges);
	} catch {
		return null;
	}
}

function AdminAudit() {
	const page = usePage<PageProps>();
	const { versions, pagination, filters, item_types } = page.props;

	const [itemType, setItemType] = useState(filters.item_type || "");
	const [itemId, setItemId] = useState(filters.item_id || "");

	const handleSearch = () => {
		router.get(
			"/admin/audit",
			{
				item_type: itemType || undefined,
				item_id: itemId || undefined,
			},
			{
				preserveState: true,
				preserveScroll: true,
			},
		);
	};

	const handleClearFilters = () => {
		setItemType("");
		setItemId("");
		router.get(
			"/admin/audit",
			{},
			{
				preserveState: true,
				preserveScroll: true,
			},
		);
	};

	const hasFilters = filters.item_type || filters.item_id;

	const handlePageChange = (pageNum: number) => {
		router.get(
			"/admin/audit",
			{
				page: pageNum,
				item_type: filters.item_type || undefined,
				item_id: filters.item_id || undefined,
			},
			{
				preserveState: true,
				preserveScroll: true,
			},
		);
	};

	const getItemLink = (version: Version) => {
		if (version.item_type === "Config") {
			return `/admin/configs/${version.item_id}`;
		}
		return null;
	};

	return (
		<>
			<Head title="Admin - Audit Log" />

			<Card>
				<CardHeader>
					<CardTitle>Audit Log</CardTitle>
					<p className="text-sm text-muted-foreground">
						All changes tracked by the system
					</p>
					<div className="mt-4 flex flex-wrap items-end gap-4">
						<div className="space-y-1">
							<Label htmlFor="item_type" className="text-xs">
								Model
							</Label>
							<Select
								value={itemType || "all"}
								onValueChange={(v) => v && setItemType(v === "all" ? "" : v)}
							>
								<SelectTrigger className="w-40">
									<SelectValue placeholder="All models" />
								</SelectTrigger>
								<SelectContent>
									<SelectItem value="all">All models</SelectItem>
									{item_types.map((type) => (
										<SelectItem key={type} value={type}>
											{type}
										</SelectItem>
									))}
								</SelectContent>
							</Select>
						</div>
						<div className="space-y-1">
							<Label htmlFor="item_id" className="text-xs">
								ID
							</Label>
							<Input
								id="item_id"
								type="text"
								placeholder="e.g., 1"
								value={itemId}
								onChange={(e) => setItemId(e.target.value)}
								onKeyDown={(e) => e.key === "Enter" && handleSearch()}
								className="w-24"
							/>
						</div>
						<Button
							variant="soft"
							size="sm"
							onClick={handleSearch}
							className="gap-2"
						>
							<MagnifyingGlass className="size-4" />
							Search
						</Button>
						{hasFilters && (
							<Button
								variant="ghost"
								size="sm"
								onClick={handleClearFilters}
								className="gap-2"
							>
								<X className="size-4" />
								Clear
							</Button>
						)}
					</div>
				</CardHeader>
				<CardContent>
					{versions.length === 0 ? (
						<p className="text-muted-foreground text-center py-8">
							No audit records found
						</p>
					) : (
						<>
							<div className="space-y-4">
								{versions.map((version) => {
									const changes = parseObjectChanges(version.object_changes);
									const itemLink = getItemLink(version);

									return (
										<div
											key={version.id}
											className="border rounded-lg p-4 space-y-2"
										>
											<div className="flex items-center justify-between flex-wrap gap-2">
												<div className="flex items-center gap-2 flex-wrap">
													<Badge
														variant={
															version.event === "create"
																? "default"
																: version.event === "destroy"
																	? "destructive"
																	: "secondary"
														}
													>
														{version.event}
													</Badge>
													<span className="text-sm font-medium">
														{itemLink ? (
															<Link href={itemLink} className="hover:underline">
																{version.item_type} #{version.item_id}
															</Link>
														) : (
															<span>
																{version.item_type} #{version.item_id}
															</span>
														)}
													</span>
													{version.whodunnit && (
														<span className="text-sm text-muted-foreground">
															by{" "}
															<span className="font-medium">
																{version.whodunnit}
															</span>
														</span>
													)}
												</div>
												<span className="text-sm text-muted-foreground">
													{new Date(version.created_at).toLocaleString()}
												</span>
											</div>

											{changes && (
												<div className="mt-2 space-y-1">
													{Object.entries(changes).map(
														([field, [oldVal, newVal]]) => (
															<div key={field} className="text-sm">
																<span className="font-medium">{field}:</span>{" "}
																{version.event === "create" ? (
																	<code className="bg-success/15 text-success-foreground px-1 rounded">
																		{String(newVal)}
																	</code>
																) : version.event === "destroy" ? (
																	<code className="bg-destructive/15 text-destructive-foreground px-1 rounded line-through">
																		{String(oldVal)}
																	</code>
																) : (
																	<>
																		<code className="bg-destructive/15 text-destructive-foreground px-1 rounded line-through">
																			{String(oldVal)}
																		</code>
																		{" → "}
																		<code className="bg-success/15 text-success-foreground px-1 rounded">
																			{String(newVal)}
																		</code>
																	</>
																)}
															</div>
														),
													)}
												</div>
											)}
										</div>
									);
								})}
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
										of {pagination.total_count} records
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

AdminAudit.layout = (page: ReactNode) => <AdminLayout>{page}</AdminLayout>;

export default AdminAudit;
