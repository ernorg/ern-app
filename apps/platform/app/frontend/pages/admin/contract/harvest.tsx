"use client";

import { Head, Link, router, usePage } from "@inertiajs/react";
import {
	ArrowLeft,
	ArrowSquareOut,
	Check,
	Copy,
	MagnifyingGlass,
} from "@phosphor-icons/react";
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
import {
	getAddressExplorerUrl,
	getBlockExplorerUrl,
	getExplorerUrl,
} from "@/lib/explorer-urls";

interface Harvest {
	id: number;
	transaction_hash: string;
	block_hash: string;
	block_number: number;
	block_timestamp: string | null;
	contract_address: string;
	underlying_yield: string;
	reward_bought: string;
	fee_taken: string;
	cumulative_reward_per_share: string;
	total_supply: string | null;
	created_at: string;
}

interface WalletSnapshot {
	id: number;
	wallet_address: string;
	wallet_id: number | null;
	balance: string;
	percentage: number;
	user_yield: string | null;
	user_rewards: string | null;
}

interface PaginationMeta {
	current_page: number;
	total_pages: number;
	total_count: number;
	per_page: number;
}

interface PageProps {
	harvest: Harvest;
	wallet_snapshots: WalletSnapshot[];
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

function formatFullAddress(address: string | undefined): string {
	if (!address) return "-";
	return address;
}

function formatAmount(
	amount: string | number | undefined,
	decimals: number = 6,
): string {
	if (!amount) return "-";
	try {
		const num = BigInt(amount);
		const formatted = Number(num) / 10 ** decimals;
		return formatted.toLocaleString(undefined, { maximumFractionDigits: 2 });
	} catch {
		return amount.toString();
	}
}

function formatUsd(amount: string | number | undefined): string {
	if (!amount) return "-";
	try {
		const num = BigInt(amount);
		const formatted = Number(num) / 10 ** 6;
		return (
			"$" +
			formatted.toLocaleString(undefined, {
				minimumFractionDigits: 2,
				maximumFractionDigits: 2,
			})
		);
	} catch {
		return amount.toString();
	}
}

function formatBtc(amount: string | number | undefined): string {
	if (!amount) return "-";
	try {
		const num = BigInt(amount);
		const formatted = Number(num) / 10 ** 8;
		return `${formatted.toLocaleString(undefined, {
			minimumFractionDigits: 8,
			maximumFractionDigits: 8,
		})} BTC`;
	} catch {
		return amount.toString();
	}
}

function formatPercentage(percentage: number | undefined): string {
	if (percentage === undefined) return "-";
	return `${percentage.toFixed(4)}%`;
}

function CopyButton({ text }: { text: string }) {
	const [copied, setCopied] = useState(false);

	const handleCopy = async () => {
		try {
			await navigator.clipboard.writeText(text);
			setCopied(true);
			setTimeout(() => setCopied(false), 2000);
		} catch (err) {
			console.error("Failed to copy:", err);
		}
	};

	return (
		<Button
			variant="ghost"
			size="sm"
			onClick={handleCopy}
			className="size-6 p-0"
		>
			{copied ? (
				<Check className="size-3 text-success" />
			) : (
				<Copy className="size-3" />
			)}
		</Button>
	);
}

function AdminHarvest() {
	const page = usePage<PageProps>();
	const {
		harvest,
		wallet_snapshots,
		pagination,
		search: initialSearch,
		explorer_url_base,
		chain_id,
	} = page.props;
	const [search, setSearch] = useState(initialSearch);
	const [isRecalculatingRewards, setIsRecalculatingRewards] = useState(false);

	const handleSearch = (e: React.FormEvent) => {
		e.preventDefault();
		router.get(
			`/admin/contract/harvests/${harvest.id}`,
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
			`/admin/contract/harvests/${harvest.id}`,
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

	const handleRecalculateRewards = () => {
		setIsRecalculatingRewards(true);
		router.post(
			`/admin/contract/harvests/${harvest.id}/recalculate-referral-rewards`,
			{},
			{
				onFinish: () => setIsRecalculatingRewards(false),
			},
		);
	};

	return (
		<>
			<Head title={`Harvest ${formatAddress(harvest.transaction_hash)}`} />
			<div className="space-y-6">
				<div className="flex items-center justify-between gap-4">
					<Button
						variant="ghost"
						size="sm"
						onClick={() => router.get("/admin/contract/harvests")}
						data-admin-allowed
					>
						<ArrowLeft className="size-4 mr-2" />
						Back to Harvests
					</Button>
					<Button
						variant="soft"
						size="sm"
						onClick={handleRecalculateRewards}
						disabled={isRecalculatingRewards}
					>
						{isRecalculatingRewards
							? "Updating rewards..."
							: "Update referral rewards"}
					</Button>
				</div>

				<div>
					<h1 className="text-3xl font-bold tracking-tight">Harvest Details</h1>
					<p className="text-muted-foreground mt-2">
						Transaction: {formatAddress(harvest.transaction_hash)}
					</p>
				</div>

				<Card>
					<CardHeader>
						<CardTitle>Harvest Information</CardTitle>
					</CardHeader>
					<CardContent>
						<div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
							<div>
								<div className="text-sm font-medium text-muted-foreground">
									Transaction Hash
								</div>
								<div className="flex items-center gap-2 mt-1">
									<code className="text-sm font-mono">
										{formatAddress(harvest.transaction_hash)}
									</code>
									<CopyButton text={harvest.transaction_hash} />
									<a
										href={getExplorerUrl(
											harvest.transaction_hash,
											explorer_url_base,
											chain_id,
										)}
										target="_blank"
										rel="noopener noreferrer"
										className="text-primary hover:underline"
									>
										<ArrowSquareOut className="size-4" />
									</a>
								</div>
							</div>
							<div>
								<div className="text-sm font-medium text-muted-foreground">
									Block Number
								</div>
								<div className="flex items-center gap-2 mt-1">
									<span className="text-sm font-mono">
										{harvest.block_number.toLocaleString()}
									</span>
									<a
										href={getBlockExplorerUrl(
											harvest.block_number,
											explorer_url_base,
											chain_id,
										)}
										target="_blank"
										rel="noopener noreferrer"
										className="text-primary hover:underline"
									>
										<ArrowSquareOut className="size-4" />
									</a>
								</div>
							</div>
							<div>
								<div className="text-sm font-medium text-muted-foreground">
									Block Hash
								</div>
								<div className="flex items-center gap-2 mt-1">
									<code className="text-sm font-mono">
										{formatAddress(harvest.block_hash)}
									</code>
									<CopyButton text={harvest.block_hash} />
									<a
										href={getBlockExplorerUrl(
											harvest.block_hash,
											explorer_url_base,
											chain_id,
										)}
										target="_blank"
										rel="noopener noreferrer"
										className="text-primary hover:underline"
									>
										<ArrowSquareOut className="size-4" />
									</a>
								</div>
							</div>
							<div>
								<div className="text-sm font-medium text-muted-foreground">
									Contract Address
								</div>
								<div className="flex items-center gap-2 mt-1">
									<code className="text-sm font-mono">
										{formatAddress(harvest.contract_address)}
									</code>
									<CopyButton text={harvest.contract_address} />
									<a
										href={getAddressExplorerUrl(
											harvest.contract_address,
											explorer_url_base,
											chain_id,
										)}
										target="_blank"
										rel="noopener noreferrer"
										className="text-primary hover:underline"
									>
										<ArrowSquareOut className="size-4" />
									</a>
								</div>
							</div>
							<div>
								<div className="text-sm font-medium text-muted-foreground">
									Underlying Yield
								</div>
								<div className="text-sm font-semibold mt-1">
									{formatUsd(harvest.underlying_yield)}
								</div>
							</div>
							<div>
								<div className="text-sm font-medium text-muted-foreground">
									Reward Bought
								</div>
								<div className="text-sm font-semibold mt-1 text-success">
									{formatBtc(harvest.reward_bought)}
								</div>
							</div>
							<div>
								<div className="text-sm font-medium text-muted-foreground">
									Fee Taken
								</div>
								<div className="text-sm font-semibold mt-1 text-destructive">
									{formatBtc(harvest.fee_taken)}
								</div>
							</div>
							<div>
								<div className="text-sm font-medium text-muted-foreground">
									Total Supply
								</div>
								<div className="text-sm mt-1">
									{harvest.total_supply
										? formatAmount(harvest.total_supply)
										: "-"}
								</div>
							</div>
							<div>
								<div className="text-sm font-medium text-muted-foreground">
									Date
								</div>
								<div className="text-sm mt-1">
									{harvest.block_timestamp
										? new Date(harvest.block_timestamp).toLocaleString()
										: new Date(harvest.created_at).toLocaleString()}
								</div>
							</div>
						</div>
					</CardContent>
				</Card>

				<Card>
					<CardHeader>
						<div className="flex items-center justify-between">
							<CardTitle>Wallet Balances</CardTitle>
							<Badge variant="secondary">
								{pagination.total_count} wallets
							</Badge>
						</div>
					</CardHeader>
					<CardContent>
						<form onSubmit={handleSearch} className="mb-4">
							<div className="flex gap-2">
								<Input
									placeholder="Search by wallet address..."
									value={search}
									onChange={(e) => setSearch(e.target.value)}
									className="flex-1"
								/>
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
							</div>
						</form>

						{wallet_snapshots.length === 0 ? (
							<div className="text-center py-12 text-muted-foreground">
								<p>No wallet snapshots found</p>
							</div>
						) : (
							<>
								<div className="overflow-x-auto">
									<table className="w-full">
										<thead>
											<tr className="border-b">
												<th className="text-left py-3 px-4 font-medium">
													Wallet Address
												</th>
												<th className="text-right py-3 px-4 font-medium">
													Balance
												</th>
												<th className="text-right py-3 px-4 font-medium">
													Percentage
												</th>
												<th className="text-right py-3 px-4 font-medium">
													User Yield
												</th>
												<th className="text-right py-3 px-4 font-medium">
													User Rewards
												</th>
											</tr>
										</thead>
										<tbody>
											{wallet_snapshots.map((snapshot) => (
												<tr
													key={snapshot.id}
													className="border-b hover:bg-card-hover"
												>
													<td className="py-3 px-4">
														<div className="flex items-center gap-2">
															{snapshot.wallet_id ? (
																<Link
																	href={`/admin/wallets/${snapshot.wallet_id}`}
																	className="hover:underline"
																>
																	<code className="text-sm font-mono">
																		{formatFullAddress(snapshot.wallet_address)}
																	</code>
																</Link>
															) : (
																<code className="text-sm font-mono">
																	{formatFullAddress(snapshot.wallet_address)}
																</code>
															)}
															<CopyButton text={snapshot.wallet_address} />
															<a
																href={getAddressExplorerUrl(
																	snapshot.wallet_address,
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
													</td>
													<td className="text-right py-3 px-4">
														<span className="text-sm">
															{formatUsd(snapshot.balance)}
														</span>
													</td>
													<td className="text-right py-3 px-4">
														<Badge variant="outline">
															{formatPercentage(snapshot.percentage)}
														</Badge>
													</td>
													<td className="text-right py-3 px-4">
														<span className="text-sm">
															{snapshot.user_yield
																? formatUsd(snapshot.user_yield)
																: "-"}
														</span>
													</td>
													<td className="text-right py-3 px-4">
														<span className="text-sm text-success">
															{snapshot.user_rewards
																? formatBtc(snapshot.user_rewards)
																: "-"}
														</span>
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

AdminHarvest.layout = (page: ReactNode) => <AdminLayout>{page}</AdminLayout>;

export default AdminHarvest;
