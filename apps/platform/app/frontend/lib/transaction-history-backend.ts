/**
 * Backend Strategy for fetching transaction history
 *
 * Fetches Deposit, Withdraw, and YieldClaimed events from our own backend API,
 * which indexes events from the blockchain into our database.
 */

import { apiFetch } from "./utils";

const BACKEND_ENDPOINT = "/api/transactions";
const BACKEND_QUERY_LIMIT = 10;

export interface BackendTransaction {
	id: string;
	type: "deposit" | "withdraw" | "yield_claimed";
	amount: number;
	fee: number | null;
	asset: string;
	amount_usd: number | null;
	date: string | null;
	tx_hash: string | null;
}

interface BackendApiResponse {
	transactions: Array<{
		id: string;
		type: "deposit" | "withdraw" | "yield_claimed";
		amount: number;
		fee?: number | null;
		asset: string;
		date: string | null;
		tx_hash: string | null;
	}>;
	total_count: number;
}

/**
 * Fetch transactions from the backend API for a specific user
 */
export async function fetchTransactionsFromBackend(
	toUsd: (amount: number, asset: "USDC" | "USDT" | "wBTC") => number | null,
	options?: {
		limit?: number;
		offset?: number;
		/** When set, only events for this vault contract are returned */
		contractAddress?: string;
	},
): Promise<{ transactions: BackendTransaction[]; totalCount: number }> {
	const limit = options?.limit ?? BACKEND_QUERY_LIMIT;
	const offset = options?.offset ?? 0;

	const url = new URL(BACKEND_ENDPOINT, window.location.origin);
	url.searchParams.set("limit", limit.toString());
	url.searchParams.set("offset", offset.toString());
	if (options?.contractAddress) {
		url.searchParams.set("contract_address", options.contractAddress);
	}

	const response = await apiFetch(url.toString());

	if (!response.ok) {
		throw new Error(
			`Backend API failed: ${response.status} ${response.statusText}`,
		);
	}

	const result = (await response.json()) as BackendApiResponse;

	const transactions: BackendTransaction[] = result.transactions.map((tx) => ({
		id: tx.id,
		type: tx.type,
		amount: tx.amount,
		fee: tx.fee ?? null,
		asset: tx.asset,
		amount_usd: toUsd(tx.amount, tx.asset as "USDC" | "USDT" | "wBTC"),
		date: tx.date,
		tx_hash: tx.tx_hash,
	}));

	return { transactions, totalCount: result.total_count };
}
