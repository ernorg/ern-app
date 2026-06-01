"use client";

import { Head, router } from "@inertiajs/react";
import {
	ArrowLeft,
	ArrowSquareOut,
	CheckCircle,
	Clock,
	SpinnerGap,
	XCircle,
} from "@phosphor-icons/react";
import type { ReactNode } from "react";
import { Badge, Button, Card, CardContent, CardHeader, CardTitle } from "ui";
import AdminLayout from "@/layouts/admin-layout";

interface RewardAllocation {
	id: number;
	status: string;
	total_amount: string;
	allocations_count: number;
	allocations_data: Record<string, string>;
	transaction_hash: string | null;
	error_message: string | null;
	block_number: number | null;
	submitted_at: string | null;
	confirmed_at: string | null;
	created_at: string;
}

interface PageProps {
	allocation: RewardAllocation;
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

function StatusBadge({ status }: { status: string }) {
	const variants: Record<
		string,
		{
			variant: "default" | "secondary" | "destructive" | "outline";
			icon: ReactNode;
			className?: string;
		}
	> = {
		pending: { variant: "secondary", icon: <Clock className="size-3 mr-1" /> },
		submitted: {
			variant: "outline",
			icon: <SpinnerGap className="size-3 mr-1 animate-spin" />,
		},
		confirmed: {
			variant: "default",
			icon: <CheckCircle className="size-3 mr-1" />,
			className: "bg-success hover:bg-success/80",
		},
		failed: {
			variant: "destructive",
			icon: <XCircle className="size-3 mr-1" />,
		},
	};

	const { variant, icon, className } = variants[status] || {
		variant: "secondary" as const,
		icon: null,
	};

	return (
		<Badge
			variant={variant}
			className={`flex items-center w-fit ${className || ""}`}
		>
			{icon}
			{status.charAt(0).toUpperCase() + status.slice(1)}
		</Badge>
	);
}

function AllocationDetail({ allocation }: PageProps) {
	return (
		<>
			<Head title={`Allocation #${allocation.id}`} />
			<div className="space-y-6">
				<div className="flex items-center gap-4">
					<Button
						variant="ghost"
						size="sm"
						data-admin-allowed
						onClick={() => router.visit("/admin/reward-contract/allocations")}
					>
						<ArrowLeft className="size-4 mr-2" />
						Back to Allocations
					</Button>
				</div>

				<div className="flex items-start justify-between">
					<div>
						<h1 className="text-3xl font-bold tracking-tight">
							Allocation #{allocation.id}
						</h1>
						<p className="text-muted-foreground mt-2">
							Created {new Date(allocation.created_at).toLocaleString()}
						</p>
					</div>
					<StatusBadge status={allocation.status} />
				</div>

				{/* Summary Card */}
				<div className="grid gap-4 md:grid-cols-3">
					<Card>
						<CardHeader className="pb-2">
							<CardTitle className="text-sm font-medium text-muted-foreground">
								Total Amount
							</CardTitle>
						</CardHeader>
						<CardContent>
							<code className="text-2xl font-mono font-bold text-success">
								{formatBtcAmount(allocation.total_amount)} wBTC
							</code>
						</CardContent>
					</Card>

					<Card>
						<CardHeader className="pb-2">
							<CardTitle className="text-sm font-medium text-muted-foreground">
								Recipients
							</CardTitle>
						</CardHeader>
						<CardContent>
							<span className="text-2xl font-bold">
								{allocation.allocations_count}
							</span>
							<span className="text-muted-foreground ml-2">wallets</span>
						</CardContent>
					</Card>

					<Card>
						<CardHeader className="pb-2">
							<CardTitle className="text-sm font-medium text-muted-foreground">
								Block Number
							</CardTitle>
						</CardHeader>
						<CardContent>
							<span className="text-2xl font-bold font-mono">
								{allocation.block_number || "-"}
							</span>
						</CardContent>
					</Card>
				</div>

				{/* Transaction Info */}
				<Card>
					<CardHeader>
						<CardTitle>Transaction Details</CardTitle>
					</CardHeader>
					<CardContent className="space-y-4">
						<div className="grid gap-4 md:grid-cols-2">
							<div>
								<p className="text-sm text-muted-foreground">
									Transaction Hash
								</p>
								{allocation.transaction_hash ? (
									<div className="flex items-center gap-2 mt-1">
										<code className="text-sm font-mono break-all">
											{allocation.transaction_hash}
										</code>
										<a
											href={`https://etherscan.io/tx/${allocation.transaction_hash}`}
											target="_blank"
											rel="noopener noreferrer"
											className="text-primary hover:underline shrink-0"
											aria-label="Open transaction on Etherscan"
										>
											<ArrowSquareOut className="size-4" />
										</a>
									</div>
								) : (
									<span className="text-sm">-</span>
								)}
							</div>
							<div>
								<p className="text-sm text-muted-foreground">Status</p>
								<div className="mt-1">
									<StatusBadge status={allocation.status} />
								</div>
							</div>
							<div>
								<p className="text-sm text-muted-foreground">Submitted At</p>
								<p className="text-sm mt-1">
									{allocation.submitted_at
										? new Date(allocation.submitted_at).toLocaleString()
										: "-"}
								</p>
							</div>
							<div>
								<p className="text-sm text-muted-foreground">Confirmed At</p>
								<p className="text-sm mt-1">
									{allocation.confirmed_at
										? new Date(allocation.confirmed_at).toLocaleString()
										: "-"}
								</p>
							</div>
						</div>

						{allocation.error_message && (
							<div className="p-4 bg-destructive/10 border border-destructive/20 rounded-lg">
								<p className="text-sm font-medium text-destructive">Error</p>
								<p className="text-sm text-destructive mt-1">
									{allocation.error_message}
								</p>
							</div>
						)}
					</CardContent>
				</Card>

				{/* Recipients Table */}
				<Card>
					<CardHeader>
						<CardTitle>Recipients ({allocation.allocations_count})</CardTitle>
					</CardHeader>
					<CardContent>
						<div className="overflow-x-auto">
							<table className="w-full">
								<thead>
									<tr className="border-b">
										<th className="text-left py-3 px-4 font-medium">
											Wallet Address
										</th>
										<th className="text-right py-3 px-4 font-medium">
											Amount (wBTC)
										</th>
									</tr>
								</thead>
								<tbody>
									{Object.entries(allocation.allocations_data).map(
										([address, amount]) => (
											<tr
												key={address}
												className="border-b hover:bg-card-hover"
											>
												<td className="py-3 px-4">
													<code className="text-sm font-mono">{address}</code>
												</td>
												<td className="py-3 px-4 text-right">
													<code className="text-sm font-mono font-semibold text-success">
														{formatBtcAmount(amount)}
													</code>
												</td>
											</tr>
										),
									)}
								</tbody>
							</table>
						</div>
					</CardContent>
				</Card>
			</div>
		</>
	);
}

AllocationDetail.layout = (page: ReactNode) => (
	<AdminLayout>{page}</AdminLayout>
);

export default AllocationDetail;
