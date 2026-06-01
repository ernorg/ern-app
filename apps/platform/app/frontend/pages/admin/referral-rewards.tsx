"use client";

import { Head, Link, router, usePage } from "@inertiajs/react";
import { ArrowSquareOut, MagnifyingGlass } from "@phosphor-icons/react";
import { type ReactNode, useState } from "react";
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
} from "ui";
import AdminLayout from "@/layouts/admin-layout";
import { getAddressExplorerUrl } from "@/lib/explorer-urls";

interface Wallet {
	id: number;
	address: string;
	referral_code: string;
}

interface Harvest {
	id: number;
	transaction_hash: string;
	block_number: number;
	block_timestamp: string;
}

interface Contract {
	id: number;
	name: string;
	contract_version: number;
}

interface Claim {
	id: number;
	transaction_hash: string;
	block_number: number;
	block_timestamp: string | null;
}

interface RewardAllocation {
	id: number;
	status: string;
}

interface ReferralReward {
	id: number;
	amount: string;
	referrer_wallet: Wallet;
	referred_wallet: Wallet;
	harvest: Harvest | null;
	contract: Contract | null;
	claim: Claim | null;
	reward_allocation: RewardAllocation | null;
}

interface PaginationMeta {
	current_page: number;
	total_pages: number;
	total_count: number;
	per_page: number;
}

interface PageProps {
	rewards: ReferralReward[];
	pagination: PaginationMeta;
	search: string;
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

function rewardDate(reward: ReferralReward): string | null {
	return (
		reward.harvest?.block_timestamp || reward.claim?.block_timestamp || null
	);
}

function rewardDateLabel(reward: ReferralReward): string {
	const date = rewardDate(reward);
	return date ? new Date(date).toLocaleString() : "—";
}

function AdminReferralRewards() {
	const page = usePage<PageProps>();
	const {
		rewards,
		pagination,
		search: initialSearch,
		explorer_url_base,
		chain_id,
	} = page.props;
	const [search, setSearch] = useState(initialSearch);

	const handleSearch = (e: React.FormEvent) => {
		e.preventDefault();
		router.get(
			"/admin/referral-rewards",
			{
				search: search || undefined,
				page: 1,
			},
			{
				preserveState: false,
			},
		);
	};

	const handlePageChange = (pageNum: number) => {
		router.get(
			"/admin/referral-rewards",
			{
				search,
				page: pageNum,
			},
			{
				preserveState: true,
				preserveScroll: true,
			},
		);
	};

	const totalRewards = rewards.reduce(
		(sum, reward) => sum + BigInt(reward.amount),
		BigInt(0),
	);

	return (
		<>
			<Head title="Admin - Referral Rewards" />
			<div className="space-y-6">
				<div>
					<h1 className="text-3xl font-bold tracking-tight">
						Referral Rewards
					</h1>
					<p className="text-muted-foreground mt-2">
						View all referral rewards earned by referrers
					</p>
				</div>

				<Card>
					<CardHeader>
						<CardTitle>Filters</CardTitle>
					</CardHeader>
					<CardContent>
						<form onSubmit={handleSearch} className="flex gap-4">
							<div className="flex-1">
								<Input
									placeholder="Search by wallet address..."
									value={search}
									onChange={(e) => setSearch(e.target.value)}
									className="w-full"
								/>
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
							<CardTitle>Referral Rewards</CardTitle>
							<Badge variant="secondary">{pagination.total_count} total</Badge>
						</div>
					</CardHeader>
					<CardContent>
						{rewards.length === 0 ? (
							<div className="text-center py-12 text-muted-foreground">
								<p>No referral rewards found</p>
							</div>
						) : (
							<>
								<div className="mb-4 p-4 bg-muted/50 rounded-lg">
									<div className="flex items-center justify-between">
										<span className="text-sm font-medium">
											Total Rewards Distributed:
										</span>
										<span className="text-lg font-bold">
											{formatBtcAmount(totalRewards.toString())} wBTC
										</span>
									</div>
								</div>

								<div className="overflow-x-auto">
									<table className="w-full">
										<thead>
											<tr className="border-b">
												<th className="text-left py-3 px-4 font-medium">
													Amount
												</th>
												<th className="text-left py-3 px-4 font-medium">
													Referrer
												</th>
												<th className="text-left py-3 px-4 font-medium">
													Referred Wallet
												</th>
												<th className="text-left py-3 px-4 font-medium">
													Source
												</th>
												<th className="text-left py-3 px-4 font-medium">
													Allocation
												</th>
												<th className="text-left py-3 px-4 font-medium">
													Date
												</th>
											</tr>
										</thead>
										<tbody>
											{rewards.map((reward) => (
												<tr
													key={reward.id}
													className="border-b hover:bg-card-hover"
												>
													<td className="py-3 px-4">
														<code className="text-sm font-mono font-semibold text-success">
															{formatBtcAmount(reward.amount)} wBTC
														</code>
													</td>
													<td className="py-3 px-4">
														<div className="flex items-center gap-2">
															<Link
																href={`/admin/wallets/${reward.referrer_wallet.id}`}
																className="hover:underline"
															>
																<code className="text-sm font-mono">
																	{formatAddress(
																		reward.referrer_wallet.address,
																	)}
																</code>
															</Link>
															<a
																href={getAddressExplorerUrl(
																	reward.referrer_wallet.address,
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
														<div className="text-xs text-muted-foreground mt-1">
															{reward.referrer_wallet.referral_code}
														</div>
													</td>
													<td className="py-3 px-4">
														<div className="flex items-center gap-2">
															<Link
																href={`/admin/wallets/${reward.referred_wallet.id}`}
																className="hover:underline"
															>
																<code className="text-sm font-mono">
																	{formatAddress(
																		reward.referred_wallet.address,
																	)}
																</code>
															</Link>
															<a
																href={getAddressExplorerUrl(
																	reward.referred_wallet.address,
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
														{reward.harvest ? (
															<Link
																href={`/admin/contract/harvests/${reward.harvest.id}`}
																className="text-sm font-mono hover:underline"
															>
																Harvest#{reward.harvest.id}
															</Link>
														) : reward.claim ? (
															<div className="text-sm font-mono">
																Claim#{reward.claim.id}
															</div>
														) : (
															<span className="text-sm text-muted-foreground">
																—
															</span>
														)}
														{reward.contract && (
															<div className="text-xs text-muted-foreground mt-1">
																V{reward.contract.contract_version}{" "}
																{reward.contract.name}
															</div>
														)}
													</td>
													<td className="py-3 px-4">
														{reward.reward_allocation ? (
															<Link
																href={`/admin/reward-contract/allocations/${reward.reward_allocation.id}`}
																className="hover:underline flex items-center gap-2"
															>
																<span className="text-sm font-mono">
																	Allocation#{reward.reward_allocation.id}
																</span>
																<Badge
																	variant={
																		reward.reward_allocation.status ===
																		"confirmed"
																			? "default"
																			: reward.reward_allocation.status ===
																					"failed"
																				? "destructive"
																				: reward.reward_allocation.status ===
																						"submitted"
																					? "outline"
																					: "secondary"
																	}
																	className={
																		reward.reward_allocation.status ===
																		"confirmed"
																			? "bg-success hover:bg-success/80"
																			: ""
																	}
																>
																	{reward.reward_allocation.status}
																</Badge>
															</Link>
														) : (
															<span className="text-sm text-muted-foreground">
																—
															</span>
														)}
													</td>
													<td className="py-3 px-4 text-sm text-muted-foreground">
														{rewardDateLabel(reward)}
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
											of {pagination.total_count} rewards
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

AdminReferralRewards.layout = (page: ReactNode) => (
	<AdminLayout>{page}</AdminLayout>
);

export default AdminReferralRewards;
