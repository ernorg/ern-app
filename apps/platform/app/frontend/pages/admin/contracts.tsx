"use client";

import { Head, Link, router } from "@inertiajs/react";
import {
	ArrowSquareOut,
	ArrowsClockwise,
	Plant,
	Plus,
	Warning,
} from "@phosphor-icons/react";
import type { ReactNode } from "react";
import { toast } from "sonner";
import { Badge, Button, Card, CardContent, CardHeader, CardTitle } from "ui";
import AdminLayout from "@/layouts/admin-layout";
import { getAddressExplorerUrl } from "@/lib/explorer-urls";
import { apiFetch } from "@/lib/utils";

interface Contract {
	id: number;
	name: string;
	address: string | null;
	underlying_asset: string;
	underlying_address: string;
	decimals: number;
	active: boolean;
	deprecated: boolean;
	start_block: number;
	created_at: string;
	updated_at: string;
	total_assets: string | null;
	last_harvest_at: string | null;
	events_count: number;
	harvests_count: number;
}

interface PageProps {
	contracts: Contract[];
	explorer_url_base: string;
	chain_id: string;
	can_create_contract: boolean;
}

function formatAddress(address: string) {
	return `${address.slice(0, 6)}...${address.slice(-4)}`;
}

function formatAmount(amount: string | null, decimals: number) {
	if (!amount) return "-";
	try {
		const num = BigInt(amount);
		const formatted = Number(num) / 10 ** decimals;
		return formatted.toLocaleString(undefined, {
			minimumFractionDigits: 2,
			maximumFractionDigits: 2,
		});
	} catch {
		return "-";
	}
}

function AdminContracts({
	contracts,
	explorer_url_base,
	chain_id,
	can_create_contract,
}: PageProps) {
	const handlePoll = async (contractId: number) => {
		try {
			const res = await apiFetch(`/admin/contracts/${contractId}/poll.json`, {
				method: "POST",
				headers: { Accept: "application/json" },
			});
			const data = (await res.json()) as { message?: string };
			if (res.ok) {
				toast.success(data.message ?? "Poll triggered");
			} else {
				toast.error(data.message ?? "Poll failed");
			}
		} catch {
			toast.error("Failed to trigger poll");
		} finally {
			router.reload();
		}
	};

	const handleHarvest = async (contractId: number) => {
		try {
			const res = await apiFetch(
				`/admin/contracts/${contractId}/harvest.json`,
				{
					method: "POST",
					headers: { Accept: "application/json" },
				},
			);
			const data = (await res.json()) as { message?: string };
			if (res.ok) {
				toast.success(data.message ?? "Harvest triggered");
			} else {
				toast.error(data.message ?? "Harvest failed");
			}
		} catch {
			toast.error("Failed to trigger harvest");
		} finally {
			router.reload();
		}
	};

	return (
		<>
			<Head title="Admin - Contracts" />

			<Card>
				<CardHeader className="flex flex-row items-center justify-between">
					<CardTitle>Contracts</CardTitle>
					{can_create_contract && (
						<Button
							variant="solid"
							colorScheme="primary"
							size="sm"
							render={<Link href="/admin/contracts/new" />}
						>
							<Plus className="size-4" />
							Deploy V2 Contract
						</Button>
					)}
				</CardHeader>
				<CardContent>
					{contracts.length === 0 ? (
						<p className="text-muted-foreground text-center py-8">
							No contracts configured.
						</p>
					) : (
						<div className="overflow-x-auto">
							<table className="w-full">
								<thead>
									<tr className="border-b">
										<th className="text-left py-3 px-4 font-semibold text-sm">
											Name
										</th>
										<th className="text-left py-3 px-4 font-semibold text-sm">
											Asset
										</th>
										<th className="text-left py-3 px-4 font-semibold text-sm">
											Address
										</th>
										<th className="text-left py-3 px-4 font-semibold text-sm">
											Total Assets
										</th>
										<th className="text-left py-3 px-4 font-semibold text-sm">
											Events
										</th>
										<th className="text-left py-3 px-4 font-semibold text-sm">
											Harvests
										</th>
										<th className="text-left py-3 px-4 font-semibold text-sm">
											Status
										</th>
										<th className="text-left py-3 px-4 font-semibold text-sm">
											Actions
										</th>
									</tr>
								</thead>
								<tbody>
									{contracts.map((contract) => {
										const contractHref = contract.address
											? `/admin/contracts/${contract.id}`
											: `/admin/contracts/new?contract_id=${contract.id}`;

										return (
											<tr
												key={contract.id}
												className="border-b last:border-b-0 hover:bg-card-hover transition-colors"
											>
												<td className="py-3 px-4">
													<Link
														href={contractHref}
														className="hover:underline font-medium"
													>
														{contract.name}
													</Link>
												</td>
												<td className="py-3 px-4">
													<Badge variant="outline">
														{contract.underlying_asset}
													</Badge>
												</td>
												<td className="py-3 px-4">
													{contract.address ? (
														<a
															href={getAddressExplorerUrl(
																contract.address,
																explorer_url_base,
																chain_id,
															)}
															target="_blank"
															rel="noopener noreferrer"
															className="inline-flex items-center gap-1 text-sm font-mono text-muted-foreground hover:text-foreground hover:underline"
														>
															{formatAddress(contract.address)}
															<ArrowSquareOut className="size-3" />
														</a>
													) : (
														<span className="text-sm text-muted-foreground">
															Not configured
														</span>
													)}
												</td>
												<td className="py-3 px-4 tabular-nums">
													$
													{formatAmount(
														contract.total_assets,
														contract.decimals,
													)}
												</td>
												<td className="py-3 px-4 tabular-nums text-muted-foreground">
													{contract.events_count.toLocaleString()}
												</td>
												<td className="py-3 px-4 tabular-nums text-muted-foreground">
													{contract.harvests_count.toLocaleString()}
												</td>
												<td className="py-3 px-4">
													<div className="flex items-center gap-1">
														<Badge
															variant={
																contract.active
																	? contract.address
																		? "success"
																		: "info"
																	: "secondary"
															}
														>
															{contract.active
																? contract.address
																	? "Live"
																	: "Coming Soon"
																: "Hidden"}
														</Badge>
														{contract.deprecated && (
															<Badge variant="warning">Deprecated</Badge>
														)}
													</div>
												</td>
												<td className="py-3 px-4">
													<div className="flex gap-1">
														{!contract.active && contract.address && (
															<Button
																variant="solid"
																size="sm"
																className="cursor-pointer border-success bg-success text-white [:hover,[data-pressed]]:bg-success/90"
																onClick={() =>
																	router.patch(
																		`/admin/contracts/${contract.id}/activate`,
																	)
																}
															>
																Publish
															</Button>
														)}
														{!contract.active && !contract.address && (
															<Button
																variant="solid"
																size="sm"
																className="cursor-pointer border-info bg-info text-white [:hover,[data-pressed]]:bg-info/90"
																onClick={() =>
																	router.patch(
																		`/admin/contracts/${contract.id}/activate`,
																	)
																}
															>
																Publish as Coming Soon
															</Button>
														)}
														{contract.active && (
															<Button
																variant="soft"
																size="sm"
																className="cursor-pointer"
																onClick={() =>
																	router.patch(
																		`/admin/contracts/${contract.id}/deactivate`,
																	)
																}
															>
																Hide
															</Button>
														)}
														{contract.active && contract.address && (
															<Button
																variant="outline"
																size="sm"
																onClick={() => handleHarvest(contract.id)}
																className="cursor-pointer gap-1"
															>
																<Plant className="size-3" />
																Harvest
															</Button>
														)}
														{contract.address && (
															<Button
																variant="soft"
																size="sm"
																onClick={() => handlePoll(contract.id)}
																className="cursor-pointer gap-1"
															>
																<ArrowsClockwise className="size-3" />
																Poll
															</Button>
														)}
														<Button
															variant={contract.deprecated ? "outline" : "soft"}
															size="sm"
															onClick={() =>
																router.patch(
																	`/admin/contracts/${contract.id}/toggle-deprecated`,
																)
															}
															className="cursor-pointer gap-1"
														>
															<Warning className="size-3" />
															{contract.deprecated
																? "Undeprecate"
																: "Deprecate"}
														</Button>
													</div>
												</td>
											</tr>
										);
									})}
								</tbody>
							</table>
						</div>
					)}
				</CardContent>
			</Card>
		</>
	);
}

AdminContracts.layout = (page: ReactNode) => <AdminLayout>{page}</AdminLayout>;

export default AdminContracts;
