"use client";

import { Head, Link, router, usePage } from "@inertiajs/react";
import {
	ArrowLeft,
	ArrowSquareOut,
	Check,
	Copy,
	CurrencyBtc,
	CurrencyDollar,
	Plus,
	Trash,
} from "@phosphor-icons/react";
import { type ReactNode, useState } from "react";
import {
	Badge,
	Button,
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
	Textarea,
} from "ui";
import AdminLayout from "@/layouts/admin-layout";
import {
	getAddressExplorerUrl,
	getBlockExplorerUrl,
} from "@/lib/explorer-urls";

interface LockedReferral {
	id: number;
	referral_code: string;
	created_at: string;
	referred_by_wallet: {
		id: number;
		address: string;
		referral_code: string;
	} | null;
}

interface Wallet {
	id: number;
	address: string;
	referral_code: string;
	first_connected_at: string | null;
	last_connect_at: string | null;
	last_ip: string | null;
	message: string | null;
	created_at: string;
	updated_at: string;
	locked_to_referral_at: string | null;
	locked_to_referral: LockedReferral | null;
}

interface ReferredWallet {
	id: number;
	address: string;
	referral_code: string;
	created_at: string;
	total_rewards: string;
	locked: boolean;
}

interface OwnReferral {
	id: number;
	referral_code: string;
	locked: boolean;
	created_at: string;
	referred_by_wallet: {
		id: number;
		address: string;
		referral_code: string;
	} | null;
}

interface WalletEvent {
	id: number;
	event_name: "Deposit" | "Withdraw" | "YieldClaimed";
	args: {
		user: string;
		amount: string;
		yieldAmount?: string;
	};
	contract_address: string;
	transaction_hash: string;
	block_number: number;
	block_timestamp: string;
}

interface PaginationMeta {
	current_page: number;
	total_pages: number;
	total_count: number;
	per_page: number;
}

interface WalletNote {
	id: number;
	content: string;
	created_at: string;
	author_user: {
		id: number;
		email: string;
	} | null;
}

interface LifetimeEarnings {
	total_wbtc_earned: number;
	usd_value: number;
}

interface PageProps {
	wallet: Wallet;
	wallet_notes: WalletNote[];
	referred_wallets: ReferredWallet[];
	own_referrals: OwnReferral[];
	wallet_events: WalletEvent[];
	events_pagination: PaginationMeta;
	lifetime_earnings: LifetimeEarnings;
	contract_names: Record<string, string>;
	explorer_url_base: string;
	chain_id: string;
}

function CopyButton({ text }: { text: string }) {
	const [copied, setCopied] = useState(false);

	const handleCopy = async () => {
		await navigator.clipboard.writeText(text);
		setCopied(true);
		setTimeout(() => setCopied(false), 2000);
	};

	return (
		<Button
			variant="ghost"
			size="sm"
			onClick={handleCopy}
			className="size-6 p-0"
			aria-label={copied ? "Copied" : "Copy value"}
		>
			{copied ? (
				<Check className="size-3 text-success" />
			) : (
				<Copy className="size-3" />
			)}
		</Button>
	);
}

function DetailRow({
	label,
	value,
	copyable = false,
}: {
	label: string;
	value: React.ReactNode;
	copyable?: boolean;
}) {
	return (
		<div className="flex flex-col gap-1 py-3 border-b last:border-b-0">
			<span className="text-sm font-medium text-muted-foreground">{label}</span>
			<div className="flex items-center gap-2">
				{typeof value === "string" ? (
					<>
						<code className="text-sm font-mono break-all">{value}</code>
						{copyable && <CopyButton text={value} />}
					</>
				) : (
					value
				)}
			</div>
		</div>
	);
}

function formatUsdAmount(amount: string): string {
	// Amounts are in 6 decimals (USDC/USDT)
	const value = BigInt(amount);
	const wholePart = value / BigInt(1e6);
	const fractionalPart = value % BigInt(1e6);
	const fractionalStr = fractionalPart
		.toString()
		.padStart(6, "0")
		.replace(/0+$/, "");
	const formatted = fractionalStr
		? `${wholePart}.${fractionalStr}`
		: wholePart.toString();
	return `$${formatted}`;
}

function formatBtcAmount(amount: string): string {
	// BTC amounts are in 8 decimals
	const value = BigInt(amount);
	const wholePart = value / BigInt(1e8);
	const fractionalPart = value % BigInt(1e8);
	const fractionalStr = fractionalPart
		.toString()
		.padStart(8, "0")
		.replace(/0+$/, "");
	const formatted = fractionalStr
		? `${wholePart}.${fractionalStr}`
		: wholePart.toString();
	return `${formatted} BTC`;
}

function getEventBadgeVariant(
	eventName: string,
): "default" | "secondary" | "outline" {
	switch (eventName) {
		case "Deposit":
			return "default";
		case "Withdraw":
			return "secondary";
		case "YieldClaimed":
			return "outline";
		default:
			return "outline";
	}
}

function formatEventAmount(event: WalletEvent): string {
	if (event.event_name === "YieldClaimed") {
		const amount = event.args.yieldAmount || event.args.amount || "0";
		return formatBtcAmount(amount);
	}
	return formatUsdAmount(event.args.amount || "0");
}

function AdminWallet({
	wallet,
	wallet_notes,
	referred_wallets,
	own_referrals,
	wallet_events,
	events_pagination,
	lifetime_earnings,
	contract_names,
	explorer_url_base,
	chain_id,
}: PageProps) {
	const { admin } = usePage<{ admin?: boolean }>().props;
	const readOnly = admin !== true;

	const [newNoteContent, setNewNoteContent] = useState("");
	const [isSubmitting, setIsSubmitting] = useState(false);

	const handleEventsPageChange = (pageNum: number) => {
		router.get(
			`/admin/wallets/${wallet.id}`,
			{
				events_page: pageNum,
			},
			{
				preserveState: true,
				preserveScroll: true,
			},
		);
	};

	const handleAddNote = () => {
		if (!newNoteContent.trim()) return;

		setIsSubmitting(true);
		router.post(
			`/admin/wallets/${wallet.id}/notes`,
			{
				note: { content: newNoteContent.trim() },
			},
			{
				preserveScroll: true,
				onSuccess: () => {
					setNewNoteContent("");
				},
				onFinish: () => {
					setIsSubmitting(false);
				},
			},
		);
	};

	const handleDeleteNote = (noteId: number) => {
		if (!confirm("Are you sure you want to delete this note?")) return;

		router.delete(`/admin/wallets/${wallet.id}/notes/${noteId}`, {
			preserveScroll: true,
		});
	};

	return (
		<>
			<Head
				title={`Admin - Wallet ${wallet.address.slice(0, 6)}...${wallet.address.slice(-4)}`}
			/>

			{/* Back button */}
			<div className="mb-4">
				<Link href="/admin/wallets">
					<Button
						variant="ghost"
						size="sm"
						className="gap-2"
						data-admin-allowed
					>
						<ArrowLeft className="size-4" />
						Back to Wallets
					</Button>
				</Link>
			</div>

			{/* Wallet Details */}
			<Card>
				<CardHeader>
					<CardTitle>Wallet Details</CardTitle>
				</CardHeader>
				<CardContent>
					<div className="grid gap-0 md:grid-cols-2 md:gap-8">
						<div>
							<DetailRow label="ID" value={wallet.id.toString()} />
							<DetailRow
								label="Address"
								value={
									<div className="flex items-center gap-2">
										<span>{wallet.address}</span>
										<a
											href={getAddressExplorerUrl(
												wallet.address,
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
								}
								copyable
							/>
							<DetailRow
								label="Referral Code"
								value={wallet.referral_code}
								copyable
							/>
							<DetailRow
								label="Message"
								value={
									wallet.message || (
										<span className="text-muted-foreground italic">
											No pending message
										</span>
									)
								}
							/>
							{(() => {
								const referral =
									wallet.locked_to_referral ||
									(own_referrals.length > 0 ? own_referrals[0] : null);
								const isLocked = !!wallet.locked_to_referral;

								if (!referral) {
									return (
										<DetailRow
											label="Referral"
											value={
												<span className="text-muted-foreground italic">
													No referral recorded
												</span>
											}
										/>
									);
								}

								return (
									<DetailRow
										label="Referral"
										value={
											<div className="space-y-1">
												<div className="flex items-center gap-2">
													{isLocked ? (
														<Badge variant="default">Locked</Badge>
													) : (
														<Badge variant="secondary">Not Locked</Badge>
													)}
													<code className="text-sm font-mono">
														{referral.referral_code}
													</code>
												</div>
												{referral.referred_by_wallet && (
													<div className="text-xs text-muted-foreground">
														Referred by:{" "}
														<Link
															href={`/admin/wallets/${referral.referred_by_wallet.id}`}
															className="hover:underline"
														>
															<code className="font-mono">
																{referral.referred_by_wallet.address.slice(
																	0,
																	6,
																)}
																...
																{referral.referred_by_wallet.address.slice(-4)}
															</code>
														</Link>
													</div>
												)}
												{wallet.locked_to_referral_at && (
													<div className="text-xs text-muted-foreground">
														Locked at:{" "}
														{new Date(
															wallet.locked_to_referral_at,
														).toLocaleString()}
													</div>
												)}
												{!isLocked && (
													<div className="text-xs text-muted-foreground italic">
														Will be locked on first deposit
													</div>
												)}
											</div>
										}
									/>
								);
							})()}
						</div>
						<div>
							<DetailRow
								label="First Connected"
								value={
									wallet.first_connected_at ? (
										new Date(wallet.first_connected_at).toLocaleString()
									) : (
										<span className="text-muted-foreground italic">
											Never connected
										</span>
									)
								}
							/>
							<DetailRow
								label="Last Connected"
								value={
									wallet.last_connect_at ? (
										new Date(wallet.last_connect_at).toLocaleString()
									) : (
										<span className="text-muted-foreground italic">
											Never connected
										</span>
									)
								}
							/>
							<DetailRow
								label="Last IP"
								value={
									wallet.last_ip || (
										<span className="text-muted-foreground italic">
											No IP recorded
										</span>
									)
								}
							/>
							<DetailRow
								label="Created At"
								value={new Date(wallet.created_at).toLocaleString()}
							/>
							<DetailRow
								label="Updated At"
								value={new Date(wallet.updated_at).toLocaleString()}
							/>
						</div>
					</div>
				</CardContent>
			</Card>

			{/* Lifetime Earnings */}
			<div className="grid gap-4 md:grid-cols-2">
				<Card>
					<CardHeader className="flex flex-row items-center justify-between space-y-0 pb-2">
						<CardTitle className="text-sm font-medium">
							Lifetime BTC Earned
						</CardTitle>
						<CurrencyBtc className="size-4 text-muted-foreground" />
					</CardHeader>
					<CardContent>
						<div className="text-2xl font-bold font-mono">
							{lifetime_earnings.total_wbtc_earned.toFixed(8)}{" "}
							<span className="text-sm font-normal text-muted-foreground">
								wBTC
							</span>
						</div>
					</CardContent>
				</Card>
				<Card>
					<CardHeader className="flex flex-row items-center justify-between space-y-0 pb-2">
						<CardTitle className="text-sm font-medium">USD Value</CardTitle>
						<CurrencyDollar className="size-4 text-muted-foreground" />
					</CardHeader>
					<CardContent>
						<div className="text-2xl font-bold font-mono">
							$
							{lifetime_earnings.usd_value.toLocaleString(undefined, {
								minimumFractionDigits: 2,
								maximumFractionDigits: 2,
							})}
						</div>
					</CardContent>
				</Card>
			</div>

			{/* Activity */}
			<Card>
				<CardHeader>
					<CardTitle>Activity ({events_pagination.total_count})</CardTitle>
					<p className="text-sm text-muted-foreground">
						Deposits, withdrawals, and yield claims for this wallet
					</p>
				</CardHeader>
				<CardContent>
					{wallet_events.length === 0 ? (
						<p className="text-muted-foreground text-center py-8">
							No activity recorded
						</p>
					) : (
						<>
							<div className="overflow-x-auto">
								<table className="w-full">
									<thead>
										<tr className="border-b">
											<th className="text-left py-3 px-4 font-semibold text-sm">
												Type
											</th>
											<th className="text-left py-3 px-4 font-semibold text-sm">
												Amount
											</th>
											<th className="text-left py-3 px-4 font-semibold text-sm">
												Contract
											</th>
											<th className="text-left py-3 px-4 font-semibold text-sm">
												Block
											</th>
											<th className="text-left py-3 px-4 font-semibold text-sm">
												Date
											</th>
										</tr>
									</thead>
									<tbody>
										{wallet_events.map((event) => (
											<tr
												key={event.id}
												className="border-b last:border-b-0 hover:bg-card-hover transition-colors"
											>
												<td className="py-3 px-4">
													<Badge
														variant={getEventBadgeVariant(event.event_name)}
													>
														{event.event_name}
													</Badge>
												</td>
												<td className="py-3 px-4">
													<code className="text-sm font-mono">
														{formatEventAmount(event)}
													</code>
												</td>
												<td className="py-3 px-4">
													<div className="flex items-center gap-2">
														<span
															className="text-sm"
															title={event.contract_address}
														>
															{contract_names[event.contract_address] ||
																`${event.contract_address.slice(0, 6)}...${event.contract_address.slice(-4)}`}
														</span>
														<a
															href={getAddressExplorerUrl(
																event.contract_address,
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
												<td className="py-3 px-4">
													<div className="flex items-center gap-2">
														<span className="text-sm text-muted-foreground">
															{event.block_number}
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
												</td>
												<td className="py-3 px-4 text-sm text-muted-foreground">
													{event.block_timestamp
														? new Date(event.block_timestamp).toLocaleString()
														: "—"}
												</td>
											</tr>
										))}
									</tbody>
								</table>
							</div>

							{/* Pagination */}
							{events_pagination.total_pages > 1 && (
								<div className="mt-6 flex items-center justify-between border-t border-border pt-4">
									<div className="text-sm text-muted-foreground">
										Showing{" "}
										{(events_pagination.current_page - 1) *
											events_pagination.per_page +
											1}{" "}
										to{" "}
										{Math.min(
											events_pagination.current_page *
												events_pagination.per_page,
											events_pagination.total_count,
										)}{" "}
										of {events_pagination.total_count} events
									</div>
									<Pagination>
										<PaginationContent>
											<PaginationItem>
												<PaginationPrevious
													render={<button type="button" />}
													onClick={() =>
														handleEventsPageChange(
															events_pagination.current_page - 1,
														)
													}
													aria-disabled={events_pagination.current_page === 1}
													className={
														events_pagination.current_page === 1
															? "pointer-events-none opacity-50"
															: ""
													}
												/>
											</PaginationItem>
											{(() => {
												const pages: (number | string)[] = [];
												const current = events_pagination.current_page;
												const total = events_pagination.total_pages;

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
																isActive={events_pagination.current_page === p}
																onClick={() =>
																	handleEventsPageChange(p as number)
																}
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
														handleEventsPageChange(
															events_pagination.current_page + 1,
														)
													}
													aria-disabled={
														events_pagination.current_page ===
														events_pagination.total_pages
													}
													className={
														events_pagination.current_page ===
														events_pagination.total_pages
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

			{/* Referred Wallets */}
			<Card>
				<CardHeader>
					<CardTitle>Referred Wallets ({referred_wallets.length})</CardTitle>
					<p className="text-sm text-muted-foreground">
						Wallets that signed up using this wallet's referral code
					</p>
				</CardHeader>
				<CardContent>
					{referred_wallets.length === 0 ? (
						<p className="text-muted-foreground text-center py-8">
							No wallets have been referred yet
						</p>
					) : (
						<div className="overflow-x-auto">
							<table className="w-full">
								<thead>
									<tr className="border-b">
										<th className="text-left py-3 px-4 font-semibold text-sm">
											Address
										</th>
										<th className="text-left py-3 px-4 font-semibold text-sm">
											Locked
										</th>
										<th className="text-right py-3 px-4 font-semibold text-sm">
											Total Rewards
										</th>
										<th className="text-left py-3 px-4 font-semibold text-sm">
											Created
										</th>
									</tr>
								</thead>
								<tbody>
									{referred_wallets.map((referredWallet) => (
										<tr
											key={referredWallet.id}
											className="border-b last:border-b-0 hover:bg-card-hover transition-colors"
										>
											<td className="py-3 px-4">
												<Link
													href={`/admin/wallets/${referredWallet.id}`}
													className="hover:underline"
												>
													<code className="text-sm font-mono">
														{referredWallet.address}
													</code>
												</Link>
											</td>
											<td className="py-3 px-4">
												{referredWallet.locked ? (
													<Badge variant="default">Locked</Badge>
												) : (
													<Badge variant="secondary">No</Badge>
												)}
											</td>
											<td className="py-3 px-4 text-right">
												<code className="text-sm font-mono font-semibold text-success">
													{formatBtcAmount(referredWallet.total_rewards)}
												</code>
											</td>
											<td className="py-3 px-4 text-sm text-muted-foreground">
												{new Date(
													referredWallet.created_at,
												).toLocaleDateString()}
											</td>
										</tr>
									))}
								</tbody>
							</table>
						</div>
					)}
				</CardContent>
			</Card>

			{/* Referrals */}
			<Card>
				<CardHeader>
					<CardTitle>Referrals ({own_referrals.length})</CardTitle>
					<p className="text-sm text-muted-foreground">
						Referrals this wallet used (when this wallet used someone else's
						referral code)
					</p>
				</CardHeader>
				<CardContent>
					{own_referrals.length === 0 ? (
						<p className="text-muted-foreground text-center py-8">
							No referrals recorded
						</p>
					) : (
						<div className="overflow-x-auto">
							<table className="w-full">
								<thead>
									<tr className="border-b">
										<th className="text-left py-3 px-4 font-semibold text-sm">
											Referral Code Used
										</th>
										<th className="text-left py-3 px-4 font-semibold text-sm">
											Locked
										</th>
										<th className="text-left py-3 px-4 font-semibold text-sm">
											Referred By
										</th>
										<th className="text-left py-3 px-4 font-semibold text-sm">
											Date
										</th>
									</tr>
								</thead>
								<tbody>
									{own_referrals.map((referral) => (
										<tr
											key={referral.id}
											className="border-b last:border-b-0 hover:bg-card-hover transition-colors"
										>
											<td className="py-3 px-4">
												<code className="text-sm font-mono">
													{referral.referral_code}
												</code>
											</td>
											<td className="py-3 px-4">
												{referral.locked ? (
													<Badge variant="default">Locked</Badge>
												) : (
													<Badge variant="secondary">No</Badge>
												)}
											</td>
											<td className="py-3 px-4">
												{referral.referred_by_wallet ? (
													<Link
														href={`/admin/wallets/${referral.referred_by_wallet.id}`}
														className="hover:underline"
													>
														<code className="text-sm font-mono">
															{referral.referred_by_wallet.address.slice(0, 6)}
															...{referral.referred_by_wallet.address.slice(-4)}
														</code>
													</Link>
												) : (
													<span className="text-muted-foreground text-sm">
														Unknown
													</span>
												)}
											</td>
											<td className="py-3 px-4 text-sm text-muted-foreground">
												{new Date(referral.created_at).toLocaleString()}
											</td>
										</tr>
									))}
								</tbody>
							</table>
						</div>
					)}
				</CardContent>
			</Card>

			{/* Notes */}
			<Card>
				<CardHeader>
					<CardTitle>Notes ({wallet_notes.length})</CardTitle>
					<p className="text-sm text-muted-foreground">
						Admin notes for this wallet
					</p>
				</CardHeader>
				<CardContent>
					{/* Add new note form */}
					<div className="mb-6 space-y-3">
						<Textarea
							placeholder="Add a note about this wallet..."
							value={newNoteContent}
							onChange={(e: React.ChangeEvent<HTMLTextAreaElement>) =>
								setNewNoteContent(e.target.value)
							}
							className="min-h-[80px]"
							disabled={readOnly}
						/>
						<Button
							variant="solid"
							colorScheme="primary"
							onClick={handleAddNote}
							disabled={readOnly || !newNoteContent.trim() || isSubmitting}
							size="sm"
							className="gap-2"
						>
							<Plus className="size-4" />
							{isSubmitting ? "Adding..." : "Add Note"}
						</Button>
					</div>

					{/* Notes list */}
					{wallet_notes.length === 0 ? (
						<p className="text-muted-foreground text-center py-4">
							No notes yet
						</p>
					) : (
						<div className="space-y-4">
							{wallet_notes.map((note) => (
								<div key={note.id} className="border rounded-lg p-4">
									<div className="flex items-start justify-between gap-4">
										<div className="flex-1 min-w-0">
											<p className="whitespace-pre-wrap break-words">
												{note.content}
											</p>
											<div className="mt-2 text-xs text-muted-foreground">
												<span>
													By{" "}
													<span className="font-medium">
														{note.author_user?.email ?? "Unknown"}
													</span>
												</span>
												<span className="mx-2">•</span>
												<span>
													{new Date(note.created_at).toLocaleString()}
												</span>
											</div>
										</div>
										<Button
											variant="ghost"
											size="sm"
											onClick={() => handleDeleteNote(note.id)}
											disabled={readOnly}
											className="text-destructive hover:text-destructive hover:bg-destructive/10"
											aria-label="Delete note"
										>
											<Trash className="size-4" />
										</Button>
									</div>
								</div>
							))}
						</div>
					)}
				</CardContent>
			</Card>
		</>
	);
}

AdminWallet.layout = (page: ReactNode) => <AdminLayout>{page}</AdminLayout>;

export default AdminWallet;
