"use client";

import { Head, usePage } from "@inertiajs/react";
import { CheckCircle, Warning, XCircle } from "@phosphor-icons/react";
import { type ReactNode, useState } from "react";
import {
	Button,
	Card,
	CardContent,
	CardHeader,
	CardTitle,
	Input,
	Label,
	Select,
	SelectContent,
	SelectItem,
	SelectTrigger,
	SelectValue,
} from "ui";
import AdminLayout from "@/layouts/admin-layout";
import { apiFetch } from "@/lib/utils";

interface Token {
	key: string;
	label: string;
	decimals: number;
}

interface Contract {
	id: number;
	name: string;
	underlying_asset: string;
	address: string | null;
}

interface PageProps {
	tokens: Token[];
	contracts: Contract[];
	chain_id: number | null;
	[key: string]: unknown;
}

interface Result {
	type: "success" | "error";
	message: string;
}

function ResultBanner({ result }: { result: Result }) {
	if (result.type === "success") {
		return (
			<div className="flex items-center gap-2 rounded-md border border-success/20 bg-success/10 p-3 text-sm text-success">
				<CheckCircle className="size-4 shrink-0" />
				{result.message}
			</div>
		);
	}
	return (
		<div className="flex items-center gap-2 rounded-md border border-destructive/50 bg-destructive/10 p-3 text-sm text-destructive">
			<XCircle className="size-4 shrink-0" />
			{result.message}
		</div>
	);
}

function AdminTestnet() {
	const { props } = usePage<PageProps>();
	const { tokens, contracts, chain_id } = props;
	const isAnvil = chain_id === 31337;

	return (
		<>
			<Head title="Testnet Operations" />

			<div className="space-y-6">
				<div>
					<h1 className="text-2xl font-bold">Testnet Operations</h1>
					<p className="text-muted-foreground mt-1">
						Manage Anvil fork state — fund wallets, set ETH balances, and
						simulate yield.
					</p>
				</div>

				{!isAnvil && (
					<div className="flex items-center gap-2 rounded-md border border-destructive/50 bg-destructive/10 p-4 text-destructive">
						<Warning className="size-5 shrink-0" />
						<p className="text-sm">
							Connected chain ID is <strong>{chain_id ?? "unknown"}</strong>,
							not Anvil (31337). Testnet operations are disabled.
						</p>
					</div>
				)}

				<div className="grid gap-6 lg:grid-cols-2">
					<FundERC20Card tokens={tokens} disabled={!isAnvil} />
					<FundETHCard disabled={!isAnvil} />
				</div>

				<SimulateYieldCard
					tokens={tokens}
					contracts={contracts}
					disabled={!isAnvil}
				/>
			</div>
		</>
	);
}

function FundERC20Card({
	tokens,
	disabled,
}: {
	tokens: Token[];
	disabled: boolean;
}) {
	const [address, setAddress] = useState("");
	const [token, setToken] = useState(tokens[0]?.key ?? "usdc");
	const [amount, setAmount] = useState("10000");
	const [submitting, setSubmitting] = useState(false);
	const [result, setResult] = useState<Result | null>(null);

	const handleSubmit = async (e: React.FormEvent) => {
		e.preventDefault();
		setSubmitting(true);
		setResult(null);
		try {
			const res = await apiFetch("/admin/testnet/fund-wallet", {
				method: "POST",
				body: JSON.stringify({ address, token, amount }),
			});
			const data = await res.json();
			setResult({
				type: data.success ? "success" : "error",
				message: data.message,
			});
		} catch {
			setResult({ type: "error", message: "Request failed" });
		} finally {
			setSubmitting(false);
		}
	};

	return (
		<Card>
			<CardHeader>
				<CardTitle>Fund ERC20 Tokens</CardTitle>
			</CardHeader>
			<CardContent>
				<form onSubmit={handleSubmit} className="space-y-4">
					<div className="space-y-2">
						<Label htmlFor="fund-erc20-address">Wallet Address</Label>
						<Input
							id="fund-erc20-address"
							placeholder="0x..."
							value={address}
							onChange={(e) => setAddress(e.target.value)}
							required
						/>
					</div>
					<div className="space-y-2">
						<Label htmlFor="fund-erc20-token">Token</Label>
						<Select value={token} onValueChange={(v) => v && setToken(v)}>
							<SelectTrigger id="fund-erc20-token">
								<SelectValue />
							</SelectTrigger>
							<SelectContent>
								{tokens.map((t) => (
									<SelectItem key={t.key} value={t.key}>
										{t.label}
									</SelectItem>
								))}
							</SelectContent>
						</Select>
					</div>
					<div className="space-y-2">
						<Label htmlFor="fund-erc20-amount">Amount</Label>
						<Input
							id="fund-erc20-amount"
							type="number"
							step="any"
							min="0"
							placeholder="10000"
							value={amount}
							onChange={(e) => setAmount(e.target.value)}
							required
						/>
					</div>
					<Button
						variant="solid"
						colorScheme="primary"
						type="submit"
						disabled={disabled || submitting}
						className="cursor-pointer"
						size="sm"
					>
						{submitting ? "Funding..." : "Fund Wallet"}
					</Button>
					{result && <ResultBanner result={result} />}
				</form>
			</CardContent>
		</Card>
	);
}

function FundETHCard({ disabled }: { disabled: boolean }) {
	const [address, setAddress] = useState("");
	const [amount, setAmount] = useState("100");
	const [submitting, setSubmitting] = useState(false);
	const [result, setResult] = useState<Result | null>(null);

	const handleSubmit = async (e: React.FormEvent) => {
		e.preventDefault();
		setSubmitting(true);
		setResult(null);
		try {
			const res = await apiFetch("/admin/testnet/fund-eth", {
				method: "POST",
				body: JSON.stringify({ address, amount }),
			});
			const data = await res.json();
			setResult({
				type: data.success ? "success" : "error",
				message: data.message,
			});
		} catch {
			setResult({ type: "error", message: "Request failed" });
		} finally {
			setSubmitting(false);
		}
	};

	return (
		<Card>
			<CardHeader>
				<CardTitle>Fund ETH</CardTitle>
			</CardHeader>
			<CardContent>
				<form onSubmit={handleSubmit} className="space-y-4">
					<div className="space-y-2">
						<Label htmlFor="fund-eth-address">Wallet Address</Label>
						<Input
							id="fund-eth-address"
							placeholder="0x..."
							value={address}
							onChange={(e) => setAddress(e.target.value)}
							required
						/>
					</div>
					<div className="space-y-2">
						<Label htmlFor="fund-eth-amount">Amount (ETH)</Label>
						<Input
							id="fund-eth-amount"
							type="number"
							step="any"
							min="0"
							placeholder="100"
							value={amount}
							onChange={(e) => setAmount(e.target.value)}
							required
						/>
					</div>
					<Button
						variant="solid"
						colorScheme="primary"
						type="submit"
						disabled={disabled || submitting}
						className="cursor-pointer"
						size="sm"
					>
						{submitting ? "Setting balance..." : "Set ETH Balance"}
					</Button>
					{result && <ResultBanner result={result} />}
				</form>
			</CardContent>
		</Card>
	);
}

function SimulateYieldCard({
	tokens,
	contracts,
	disabled,
}: {
	tokens: Token[];
	contracts: Contract[];
	disabled: boolean;
}) {
	const [providerAddress, setProviderAddress] = useState("");
	const [token, setToken] = useState(tokens[0]?.key ?? "usdc");
	const [amount, setAmount] = useState("420");
	const [submitting, setSubmitting] = useState(false);
	const [result, setResult] = useState<Result | null>(null);

	const handleSubmit = async (e: React.FormEvent) => {
		e.preventDefault();
		setSubmitting(true);
		setResult(null);
		try {
			const res = await apiFetch("/admin/testnet/simulate-yield", {
				method: "POST",
				body: JSON.stringify({
					provider_address: providerAddress,
					token,
					amount,
				}),
			});
			const data = await res.json();
			setResult({
				type: data.success ? "success" : "error",
				message: data.message,
			});
		} catch {
			setResult({ type: "error", message: "Request failed" });
		} finally {
			setSubmitting(false);
		}
	};

	return (
		<Card>
			<CardHeader>
				<CardTitle>Simulate Yield</CardTitle>
			</CardHeader>
			<CardContent>
				<form onSubmit={handleSubmit} className="space-y-4">
					<div className="space-y-2">
						<Label htmlFor="yield-provider">Mock Provider Address</Label>
						<Input
							id="yield-provider"
							placeholder="0x... (AaveMock or SparkMock provider address)"
							value={providerAddress}
							onChange={(e) => setProviderAddress(e.target.value)}
							required
						/>
						{contracts.length > 0 && (
							<p className="text-xs text-muted-foreground">
								Active contracts:{" "}
								{contracts
									.map(
										(c) =>
											`${c.name}${c.address ? ` (${c.address.slice(0, 8)}...)` : ""}`,
									)
									.join(", ")}
							</p>
						)}
					</div>
					<div className="space-y-2">
						<Label htmlFor="yield-token">Underlying Token</Label>
						<Select value={token} onValueChange={(v) => v && setToken(v)}>
							<SelectTrigger id="yield-token">
								<SelectValue />
							</SelectTrigger>
							<SelectContent>
								{tokens
									.filter((t) => t.key !== "wbtc")
									.map((t) => (
										<SelectItem key={t.key} value={t.key}>
											{t.label}
										</SelectItem>
									))}
							</SelectContent>
						</Select>
					</div>
					<div className="space-y-2">
						<Label htmlFor="yield-amount">Yield Amount (in token units)</Label>
						<Input
							id="yield-amount"
							type="number"
							step="any"
							min="0"
							placeholder="420"
							value={amount}
							onChange={(e) => setAmount(e.target.value)}
							required
						/>
					</div>
					<Button
						variant="solid"
						colorScheme="primary"
						type="submit"
						disabled={disabled || submitting}
						className="cursor-pointer"
						size="sm"
					>
						{submitting ? "Simulating..." : "Simulate Yield"}
					</Button>
					{result && <ResultBanner result={result} />}
				</form>
			</CardContent>
		</Card>
	);
}

AdminTestnet.layout = (page: ReactNode) => <AdminLayout>{page}</AdminLayout>;

export default AdminTestnet;
