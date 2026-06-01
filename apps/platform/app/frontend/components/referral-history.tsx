import { Question } from "@phosphor-icons/react";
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
	Tooltip,
	TooltipContent,
	TooltipTrigger,
} from "ui";
import type { ReferralHistoryTranslations } from "@/lib/types";

export interface ReferralData {
	address: string;
	created_at: string;
	first_deposit_at: string | null;
	expires_at: string | null;
	total_yield: number;
	your_reward: number;
	status: "pending" | "active" | "expired";
}

interface ReferralHistoryProps {
	referrals: ReferralData[];
	translations: ReferralHistoryTranslations;
	referralCookieMaxAgeDays: number;
	isWalletConnected?: boolean;
}

function formatAddress(address: string) {
	return `${address.slice(0, 6)}...${address.slice(-4)}`;
}

function calculateLinkExpiry(createdAt: string, maxAgeDays: number): string {
	const created = new Date(createdAt);
	const expiry = new Date(created.getTime() + maxAgeDays * 24 * 60 * 60 * 1000);
	return expiry.toISOString();
}

interface ColumnHeaderProps {
	label: string;
	tooltip: string;
	align?: "left" | "right";
}

function ColumnHeader({ label, tooltip, align = "left" }: ColumnHeaderProps) {
	return (
		<TableHead className={align === "right" ? "text-right" : undefined}>
			<span className="inline-flex items-center gap-1">
				{label}
				<Tooltip>
					<TooltipTrigger
						render={
							<button
								type="button"
								className="inline-flex cursor-help"
								aria-label={`Help: ${label}`}
							/>
						}
					>
						<Question className="size-3.5 text-muted-foreground/60" />
					</TooltipTrigger>
					<TooltipContent side="top" className="max-w-xs">
						{tooltip}
					</TooltipContent>
				</Tooltip>
			</span>
		</TableHead>
	);
}

interface MobileLabelProps {
	label: string;
	tooltip: string;
}

function MobileLabel({ label, tooltip }: MobileLabelProps) {
	return (
		<p className="flex items-center gap-1 text-xs text-muted-foreground">
			{label}
			<Tooltip>
				<TooltipTrigger
					render={
						<button
							type="button"
							className="inline-flex cursor-help"
							aria-label={`Help: ${label}`}
						/>
					}
				>
					<Question className="size-3 text-muted-foreground/60" />
				</TooltipTrigger>
				<TooltipContent side="top" className="max-w-xs">
					{tooltip}
				</TooltipContent>
			</Tooltip>
		</p>
	);
}

function ReferralHistorySkeleton({
	translations,
}: {
	translations: ReferralHistoryTranslations;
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
								<Skeleton className="h-4 w-24" />
								<Skeleton className="h-5 w-16" />
							</div>
							<div className="mt-3 grid grid-cols-2 gap-3">
								{[1, 2, 3, 4].map((j) => (
									<div key={j}>
										<Skeleton className="mb-1 h-3 w-16" />
										<Skeleton className="h-4 w-20" />
									</div>
								))}
							</div>
						</div>
					))}
				</div>
				{/* Desktop skeleton */}
				<div className="hidden md:block">
					<div className="mb-3 flex gap-4 border-b border-foreground/5 pb-3">
						{[1, 2, 3, 4, 5, 6].map((i) => (
							<Skeleton key={i} className="h-4 w-20" />
						))}
					</div>
					{[1, 2, 3].map((i) => (
						<div
							key={i}
							className="flex gap-4 border-b border-foreground/5 py-3 last:border-0"
						>
							{[1, 2, 3, 4, 5, 6].map((j) => (
								<Skeleton key={j} className="h-4 w-20" />
							))}
						</div>
					))}
				</div>
			</CardContent>
		</Card>
	);
}

export function ReferralHistory({
	referrals,
	translations,
	referralCookieMaxAgeDays,
	isWalletConnected = true,
}: ReferralHistoryProps) {
	const PAGE_SIZE = 10;
	const [currentPage, setCurrentPage] = useState(1);
	const totalPages = Math.ceil(referrals.length / PAGE_SIZE);
	const paginatedReferrals = referrals.slice(
		(currentPage - 1) * PAGE_SIZE,
		currentPage * PAGE_SIZE,
	);

	// Show skeleton when wallet is not connected
	if (!isWalletConnected) {
		return <ReferralHistorySkeleton translations={translations} />;
	}

	if (referrals.length === 0) {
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

	const isPending = (status: ReferralData["status"]) => status === "pending";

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
					{paginatedReferrals.map((referral) => {
						const linkExpiry = calculateLinkExpiry(
							referral.created_at,
							referralCookieMaxAgeDays,
						);
						return (
							<div
								key={referral.address}
								className="rounded-lg bg-muted/30 p-4"
							>
								<div className="flex items-center justify-between">
									<span className="font-mono text-sm">
										{formatAddress(referral.address)}
									</span>
									<StatusBadge
										status={referral.status}
										translations={translations.status}
									/>
								</div>
								<div className="mt-3 grid grid-cols-2 gap-3 text-sm">
									<div>
										<MobileLabel
											label={translations.columns.first_deposit}
											tooltip={translations.tooltips.first_deposit}
										/>
										<p className="font-medium">
											{referral.first_deposit_at
												? new Date(
														referral.first_deposit_at,
													).toLocaleDateString("en-US", {
														month: "short",
														day: "numeric",
														year: "2-digit",
													})
												: "—"}
										</p>
									</div>
									<div>
										{isPending(referral.status) ? (
											<>
												<MobileLabel
													label={translations.columns.link_expiry}
													tooltip={translations.tooltips.link_expiry}
												/>
												<p className="text-[11px] text-muted-foreground/70">
													{translations.expiry_labels.link_expiry}
												</p>
												<p className="font-medium">
													{new Date(linkExpiry).toLocaleDateString("en-US", {
														month: "short",
														day: "numeric",
														year: "2-digit",
													})}
												</p>
											</>
										) : (
											<>
												<MobileLabel
													label={translations.columns.yield_rewards_until}
													tooltip={translations.tooltips.yield_rewards_until}
												/>
												<p className="text-[11px] text-muted-foreground/70">
													{translations.expiry_labels.yield_rewards_until}
												</p>
												<p className="font-medium">
													{referral.expires_at
														? new Date(referral.expires_at).toLocaleDateString(
																"en-US",
																{
																	month: "short",
																	day: "numeric",
																	year: "2-digit",
																},
															)
														: "—"}
												</p>
											</>
										)}
									</div>
									<div>
										<MobileLabel
											label={translations.columns.status}
											tooltip={translations.tooltips.status}
										/>
										<StatusBadge
											status={referral.status}
											translations={translations.status}
										/>
									</div>
									{!isPending(referral.status) && (
										<>
											<div>
												<MobileLabel
													label={translations.columns.their_yield}
													tooltip={translations.tooltips.their_yield}
												/>
												<p className="font-mono tabular-nums">
													{(referral.total_yield ?? 0).toFixed(8)} wBTC
												</p>
											</div>
											<div>
												<MobileLabel
													label={translations.columns.your_reward}
													tooltip={translations.tooltips.your_reward}
												/>
												<p className="font-mono tabular-nums text-primary">
													{(referral.your_reward ?? 0).toFixed(8)} wBTC
												</p>
											</div>
										</>
									)}
								</div>
							</div>
						);
					})}
				</div>

				{/* Desktop: Table layout */}
				<div className="hidden md:block">
					<Table>
						<TableHeader>
							<TableRow>
								<ColumnHeader
									label={translations.columns.wallet}
									tooltip={translations.tooltips.wallet}
								/>
								<ColumnHeader
									label={translations.columns.first_deposit}
									tooltip={translations.tooltips.first_deposit}
								/>
								<ColumnHeader
									label={translations.columns.expiry}
									tooltip={translations.tooltips.expiry}
								/>
								<ColumnHeader
									label={translations.columns.their_yield}
									tooltip={translations.tooltips.their_yield}
									align="right"
								/>
								<ColumnHeader
									label={translations.columns.your_reward}
									tooltip={translations.tooltips.your_reward}
									align="right"
								/>
								<ColumnHeader
									label={translations.columns.status}
									tooltip={translations.tooltips.status}
									align="right"
								/>
							</TableRow>
						</TableHeader>
						<TableBody>
							{paginatedReferrals.map((referral) => {
								const linkExpiry = calculateLinkExpiry(
									referral.created_at,
									referralCookieMaxAgeDays,
								);
								return (
									<TableRow key={referral.address}>
										<TableCell className="font-mono text-xs">
											{formatAddress(referral.address)}
										</TableCell>
										<TableCell className="text-muted-foreground">
											{referral.first_deposit_at
												? new Date(
														referral.first_deposit_at,
													).toLocaleDateString("en-US", {
														month: "short",
														day: "numeric",
														year: "numeric",
													})
												: "—"}
										</TableCell>
										<TableCell className="text-muted-foreground">
											<span className="block text-xs text-muted-foreground/70">
												{isPending(referral.status)
													? translations.expiry_labels.link_expiry
													: translations.expiry_labels.yield_rewards_until}
											</span>
											{isPending(referral.status)
												? new Date(linkExpiry).toLocaleDateString("en-US", {
														month: "short",
														day: "numeric",
														year: "numeric",
													})
												: referral.expires_at
													? new Date(referral.expires_at).toLocaleDateString(
															"en-US",
															{
																month: "short",
																day: "numeric",
																year: "numeric",
															},
														)
													: "—"}
										</TableCell>
										<TableCell className="text-right font-mono tabular-nums">
											{isPending(referral.status)
												? "—"
												: `${(referral.total_yield ?? 0).toFixed(8)} wBTC`}
										</TableCell>
										<TableCell className="text-right font-mono tabular-nums text-primary">
											{isPending(referral.status)
												? "—"
												: `${(referral.your_reward ?? 0).toFixed(8)} wBTC`}
										</TableCell>
										<TableCell className="text-right">
											<StatusBadge
												status={referral.status}
												translations={translations.status}
											/>
										</TableCell>
									</TableRow>
								);
							})}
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

interface StatusBadgeProps {
	status: ReferralData["status"];
	translations: ReferralHistoryTranslations["status"];
}

function StatusBadge({ status, translations }: StatusBadgeProps) {
	switch (status) {
		case "active":
			return <Badge variant="success">{translations.active}</Badge>;
		case "pending":
			return <Badge variant="warning">{translations.pending}</Badge>;
		case "expired":
			return <Badge variant="secondary">{translations.expired}</Badge>;
	}
}
