"use client";

import { Head, Link, router, useForm } from "@inertiajs/react";
import {
	ArrowLeft,
	ArrowSquareOut,
	ClockCounterClockwise,
	GearSix,
	SpinnerGap,
} from "@phosphor-icons/react";
import { type FormEvent, type ReactNode, useState } from "react";
import {
	Badge,
	Button,
	Card,
	CardContent,
	CardHeader,
	CardTitle,
	Input,
	Label,
	Switch,
} from "ui";
import AdminLayout from "@/layouts/admin-layout";

interface Contract {
	id: number;
	name: string;
	address: string;
	underlying_asset: string;
	underlying_address: string;
	decimals: number;
	active: boolean;
	start_block: number;
	total_assets: string | null;
	last_harvest_at: string | null;
	last_indexed_block: number;
	created_at: string;
	updated_at: string;
}

interface ContractEvent {
	id: number;
	event_name: string;
	args: Record<string, string>;
	transaction_hash: string;
	block_number: number;
	block_timestamp: string | null;
}

interface Harvest {
	id: number;
	transaction_hash: string;
	block_number: number;
	block_timestamp: string | null;
	underlying_yield: string;
	reward_bought: string;
	fee_taken: string;
	total_supply: string | null;
	created_at: string;
}

interface PageProps {
	contract: Contract;
	recent_events: ContractEvent[];
	recent_harvests: Harvest[];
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

function AdminContract({
	contract,
	recent_events,
	recent_harvests,
}: PageProps) {
	const form = useForm({
		start_block: contract.start_block,
	});

	const isDirty = form.isDirty;
	const [saving, setSaving] = useState(false);

	function handleSubmit(e: FormEvent) {
		e.preventDefault();
		setSaving(true);
		router.patch(
			`/admin/contracts/${contract.id}`,
			{ contract: form.data },
			{ onFinish: () => setSaving(false) },
		);
	}

	return (
		<>
			<Head title={`Admin - Contract: ${contract.name}`} />

			{/* Back button */}
			<div className="mb-4">
				<Link href="/admin/contracts">
					<Button
						variant="ghost"
						size="sm"
						className="gap-2"
						data-admin-allowed
					>
						<ArrowLeft className="size-4" />
						Back to Contracts
					</Button>
				</Link>
			</div>

			<div className="grid gap-8 lg:grid-cols-2">
				{/* Edit Form */}
				<Card>
					<CardHeader>
						<CardTitle>Contract Details</CardTitle>
					</CardHeader>
					<CardContent>
						<form onSubmit={handleSubmit}>
							<div className="space-y-6">
								<div className="space-y-2">
									<Label htmlFor="name">Name</Label>
									<Input
										id="name"
										type="text"
										value={contract.name}
										readOnly
										disabled
									/>
								</div>

								<div className="space-y-2">
									<Label htmlFor="address">Contract Address</Label>
									<Input
										id="address"
										type="text"
										value={contract.address}
										className="font-mono"
										readOnly
										disabled
									/>
								</div>

								<div className="space-y-2">
									<Label htmlFor="underlying_asset">Underlying Asset</Label>
									<Input
										id="underlying_asset"
										type="text"
										value={contract.underlying_asset}
										readOnly
										disabled
									/>
								</div>

								<div className="space-y-2">
									<Label htmlFor="underlying_address">
										Underlying Token Address
									</Label>
									<Input
										id="underlying_address"
										type="text"
										value={contract.underlying_address}
										className="font-mono"
										readOnly
										disabled
									/>
								</div>

								<div className="grid grid-cols-3 gap-4">
									<div className="space-y-2">
										<Label htmlFor="decimals">Decimals</Label>
										<Input
											id="decimals"
											type="number"
											value={contract.decimals.toString()}
											min="1"
											max="18"
											readOnly
											disabled
										/>
									</div>

									<div className="space-y-2">
										<Label htmlFor="start_block">Start Block</Label>
										<Input
											id="start_block"
											type="number"
											value={form.data.start_block.toString()}
											min="0"
											onChange={(e) =>
												form.setData(
													"start_block",
													Number.parseInt(e.target.value, 10) || 0,
												)
											}
										/>
									</div>

									<div className="space-y-2">
										<Label htmlFor="last_indexed_block">
											Last Indexed Block
										</Label>
										<Input
											id="last_indexed_block"
											type="number"
											value={contract.last_indexed_block.toString()}
											min="0"
											readOnly
											disabled
										/>
									</div>
								</div>

								<div className="flex items-center justify-between rounded-lg border p-4">
									<div className="space-y-0.5">
										<Label htmlFor="active">Live</Label>
										<p className="text-sm text-muted-foreground">
											Enable event polling for this contract
										</p>
									</div>
									<Switch
										id="active"
										checked={contract.active}
										onCheckedChange={(checked) => {
											const action = checked ? "activate" : "deactivate";
											router.patch(`/admin/contracts/${contract.id}/${action}`);
										}}
									/>
								</div>

								{isDirty && (
									<Button
										type="submit"
										variant="solid"
										colorScheme="primary"
										size="sm"
										className="gap-2"
										data-admin-allowed
										disabled={saving}
									>
										{saving && <SpinnerGap className="size-4 animate-spin" />}
										{saving ? "Saving…" : "Save Changes"}
									</Button>
								)}

								<div className="pt-4 border-t text-sm text-muted-foreground space-y-1">
									<p>
										Created: {new Date(contract.created_at).toLocaleString()}
									</p>
									<p>
										Last updated:{" "}
										{new Date(contract.updated_at).toLocaleString()}
									</p>
								</div>
							</div>
						</form>

						<div className="mt-6 pt-6 border-t flex items-center gap-4 flex-wrap">
							<Link href={`/admin/contracts/${contract.id}/manage`}>
								<Button
									variant="solid"
									colorScheme="primary"
									className="gap-2"
									data-admin-allowed
									size="sm"
								>
									<GearSix className="size-4" />
									Manage On-Chain
								</Button>
							</Link>
							<Link
								href={`/admin/audit?item_type=Contract&item_id=${contract.id}`}
							>
								<Button
									variant="soft"
									className="gap-2"
									data-admin-allowed
									size="sm"
								>
									<ClockCounterClockwise className="size-4" />
									Audit Log
								</Button>
							</Link>
						</div>
					</CardContent>
				</Card>

				{/* Cached Values */}
				<Card>
					<CardHeader>
						<CardTitle>Cached Values</CardTitle>
					</CardHeader>
					<CardContent>
						<div className="space-y-3">
							<div className="flex items-center justify-between p-3 rounded-lg border">
								<div>
									<p className="font-mono text-sm">total_assets</p>
								</div>
								<code className="font-mono text-sm bg-muted px-2 py-1 rounded">
									{contract.total_assets || "0"}
								</code>
							</div>
							<div className="flex items-center justify-between p-3 rounded-lg border">
								<div>
									<p className="font-mono text-sm">last_harvest_at</p>
								</div>
								<code className="font-mono text-sm bg-muted px-2 py-1 rounded">
									{contract.last_harvest_at
										? new Date(contract.last_harvest_at).toLocaleString()
										: "Never"}
								</code>
							</div>
						</div>
					</CardContent>
				</Card>
			</div>

			{/* Recent Events */}
			<Card>
				<CardHeader className="flex flex-row items-center justify-between">
					<CardTitle>Recent Events</CardTitle>
					<Link href={`/admin/events?contract_address=${contract.address}`}>
						<Button variant="soft" size="sm" className="gap-2">
							View All
							<ArrowSquareOut className="size-4" />
						</Button>
					</Link>
				</CardHeader>
				<CardContent>
					{recent_events.length === 0 ? (
						<p className="text-muted-foreground text-center py-4">
							No events yet
						</p>
					) : (
						<div className="overflow-x-auto">
							<table className="w-full">
								<thead>
									<tr className="border-b">
										<th className="text-left py-2 px-3 font-semibold text-sm">
											Event
										</th>
										<th className="text-left py-2 px-3 font-semibold text-sm">
											Block
										</th>
										<th className="text-left py-2 px-3 font-semibold text-sm">
											Transaction
										</th>
									</tr>
								</thead>
								<tbody>
									{recent_events.map((event) => (
										<tr key={event.id} className="border-b last:border-b-0">
											<td className="py-2 px-3">
												<Badge variant="outline">{event.event_name}</Badge>
											</td>
											<td className="py-2 px-3 tabular-nums text-sm text-muted-foreground">
												{event.block_number.toLocaleString()}
											</td>
											<td className="py-2 px-3">
												<code className="text-xs font-mono text-muted-foreground">
													{event.transaction_hash.slice(0, 10)}...
												</code>
											</td>
										</tr>
									))}
								</tbody>
							</table>
						</div>
					)}
				</CardContent>
			</Card>

			{/* Recent Harvests */}
			<Card>
				<CardHeader className="flex flex-row items-center justify-between">
					<CardTitle>Recent Harvests</CardTitle>
					<Link
						href={`/admin/contract/harvests?contract_address=${contract.address}`}
					>
						<Button variant="soft" size="sm" className="gap-2">
							View All
							<ArrowSquareOut className="size-4" />
						</Button>
					</Link>
				</CardHeader>
				<CardContent>
					{recent_harvests.length === 0 ? (
						<p className="text-muted-foreground text-center py-4">
							No harvests yet
						</p>
					) : (
						<div className="overflow-x-auto">
							<table className="w-full">
								<thead>
									<tr className="border-b">
										<th className="text-left py-2 px-3 font-semibold text-sm">
											Block
										</th>
										<th className="text-right py-2 px-3 font-semibold text-sm">
											Underlying Yield
										</th>
										<th className="text-right py-2 px-3 font-semibold text-sm">
											Reward Bought
										</th>
										<th className="text-right py-2 px-3 font-semibold text-sm">
											Fee Taken
										</th>
										<th className="text-right py-2 px-3 font-semibold text-sm">
											Total Assets
										</th>
										<th className="text-right py-2 px-3 font-semibold text-sm">
											Timestamp
										</th>
									</tr>
								</thead>
								<tbody>
									{recent_harvests.map((harvest) => (
										<tr
											key={harvest.id}
											className="border-b last:border-b-0 hover:bg-card-hover transition-colors"
										>
											<td className="py-2 px-3 tabular-nums text-sm">
												<Link
													href={`/admin/contract/harvests/${harvest.id}`}
													className="hover:underline"
												>
													{harvest.block_number.toLocaleString()}
												</Link>
											</td>
											<td className="py-2 px-3 text-right">
												<span className="text-sm font-medium">
													{formatUsd(harvest.underlying_yield)}
												</span>
											</td>
											<td className="py-2 px-3 text-right">
												<span className="text-sm font-medium text-success">
													{formatBtc(harvest.reward_bought)}
												</span>
											</td>
											<td className="py-2 px-3 text-right">
												<span className="text-sm font-medium text-destructive">
													{formatBtc(harvest.fee_taken)}
												</span>
											</td>
											<td className="py-2 px-3 text-right">
												<span className="text-sm font-medium">
													{harvest.total_supply
														? formatUsd(harvest.total_supply)
														: "-"}
												</span>
											</td>
											<td className="py-2 px-3 text-right">
												<span className="text-sm text-muted-foreground">
													{harvest.block_timestamp
														? new Date(harvest.block_timestamp).toLocaleString()
														: new Date(harvest.created_at).toLocaleString()}
												</span>
											</td>
										</tr>
									))}
								</tbody>
							</table>
						</div>
					)}
				</CardContent>
			</Card>
		</>
	);
}

AdminContract.layout = (page: ReactNode) => <AdminLayout>{page}</AdminLayout>;

export default AdminContract;
