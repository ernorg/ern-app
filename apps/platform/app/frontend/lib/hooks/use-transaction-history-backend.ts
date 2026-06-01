import { useCallback, useEffect, useRef, useState } from "react";
import type { Address } from "viem";
import type { DashboardTransaction } from "@/components/transaction-history";
import { useExchangeRates } from "@/lib/exchange-rates";
import {
	type BackendTransaction,
	fetchTransactionsFromBackend,
} from "@/lib/transaction-history-backend";

interface UseTransactionHistoryBackendOptions {
	address: Address | undefined;
	pageSize: number;
	/** When set, API returns only transactions for this vault */
	contractAddress?: string;
}

interface UseTransactionHistoryBackendReturn {
	transactions: DashboardTransaction[];
	loading: boolean;
	loadingMore: boolean;
	hasMoreToScan: boolean;
	totalCount: number | null;
	newTxIds: Set<string>;
	fetchTransactions: () => Promise<void>;
	loadMoreTransactions: () => Promise<void>;
	loadPage: (page: number) => Promise<void>;
	setTransactions: (txs: DashboardTransaction[]) => void;
	setHasMoreToScan: (hasMore: boolean) => void;
	setNewTxIds: (ids: Set<string>) => void;
}

export function useTransactionHistoryBackend({
	address,
	pageSize,
	contractAddress,
}: UseTransactionHistoryBackendOptions): UseTransactionHistoryBackendReturn {
	const { toUsd } = useExchangeRates();
	const [transactions, setTransactions] = useState<DashboardTransaction[]>([]);
	const [loading, setLoading] = useState(false);
	const [loadingMore, setLoadingMore] = useState(false);
	const [hasMoreToScan, setHasMoreToScan] = useState(false);
	const [totalCount, setTotalCount] = useState<number | null>(null);
	const [newTxIds, setNewTxIds] = useState<Set<string>>(new Set());
	const hasLoadedRef = useRef(false);
	const prevTxIdsRef = useRef<Set<string>>(new Set());
	const fetchingRef = useRef(false);
	const backendOffsetRef = useRef<number>(0);
	const currentLoadedPageRef = useRef<number>(1);

	const fetchTransactions = useCallback(async () => {
		if (!address) {
			setTransactions([]);
			return;
		}

		// Prevent concurrent fetches
		if (fetchingRef.current) return;
		fetchingRef.current = true;

		if (!hasLoadedRef.current) {
			setLoading(true);
		}

		try {
			// Fetch fresh data from backend API
			const { transactions: backendTxs, totalCount: backendTotalCount } =
				await fetchTransactionsFromBackend(toUsd, {
					limit: pageSize,
					contractAddress,
				});
			setTotalCount(backendTotalCount);

			// Convert BackendTransaction to DashboardTransaction
			const freshTxs: DashboardTransaction[] = backendTxs.map(
				(tx: BackendTransaction) => ({
					id: tx.id,
					type: tx.type,
					amount: tx.amount,
					fee: tx.fee,
					asset: tx.asset,
					amount_usd: tx.amount_usd,
					date: tx.date,
					tx_hash: tx.tx_hash,
				}),
			);

			// Sort by date descending
			const sorted = freshTxs.sort((a, b) => {
				const left = a.date ? new Date(a.date).getTime() : 0;
				const right = b.date ? new Date(b.date).getTime() : 0;
				return right - left;
			});

			// Derive hasMore from totalCount
			setHasMoreToScan(backendTxs.length < backendTotalCount);
			backendOffsetRef.current = backendTxs.length;

			// Highlight newly appeared rows
			if (hasLoadedRef.current) {
				const freshIds = new Set(
					sorted
						.filter((t) => !prevTxIdsRef.current.has(t.id))
						.map((t) => t.id),
				);
				if (freshIds.size > 0) {
					setNewTxIds(freshIds);
					setTimeout(() => setNewTxIds(new Set()), 2000);
				}
			}

			prevTxIdsRef.current = new Set(sorted.map((t) => t.id));
			setTransactions(sorted);
			currentLoadedPageRef.current = 1;
			hasLoadedRef.current = true;
		} finally {
			fetchingRef.current = false;
			setLoading(false);
		}
	}, [address, contractAddress, toUsd, pageSize]);

	const loadMoreTransactions = useCallback(async () => {
		if (!address) return;
		if (fetchingRef.current) return;

		fetchingRef.current = true;
		setLoadingMore(true);

		try {
			const { transactions: backendTxs, totalCount: backendTotalCount } =
				await fetchTransactionsFromBackend(toUsd, {
					limit: pageSize,
					offset: backendOffsetRef.current,
					contractAddress,
				});
			setTotalCount(backendTotalCount);

			if (backendTxs.length === 0) {
				setHasMoreToScan(false);
			} else {
				const newTxs: DashboardTransaction[] = backendTxs.map(
					(tx: BackendTransaction) => ({
						id: tx.id,
						type: tx.type,
						amount: tx.amount,
						fee: tx.fee,
						asset: tx.asset,
						amount_usd: tx.amount_usd,
						date: tx.date,
						tx_hash: tx.tx_hash,
					}),
				);

				// Merge with existing transactions
				const seenIds = new Set(transactions.map((t) => t.id));
				const uniqueNewTxs = newTxs.filter((tx) => !seenIds.has(tx.id));

				const allTxs = [...transactions, ...uniqueNewTxs];
				const sorted = allTxs.sort((a, b) => {
					const left = a.date ? new Date(a.date).getTime() : 0;
					const right = b.date ? new Date(b.date).getTime() : 0;
					return right - left;
				});

				setTransactions(sorted);
				prevTxIdsRef.current = new Set(sorted.map((t) => t.id));
				backendOffsetRef.current += backendTxs.length;
				// Derive hasMore from totalCount
				setHasMoreToScan(backendOffsetRef.current < backendTotalCount);
			}
		} finally {
			fetchingRef.current = false;
			setLoadingMore(false);
		}
	}, [address, contractAddress, transactions, toUsd, pageSize]);

	// Load a specific page directly (for jumping to non-adjacent pages)
	// This replaces the transactions array with just the target page's data
	const loadPage = useCallback(
		async (page: number) => {
			if (!address) return;
			if (fetchingRef.current) return;
			// Skip if we already have this page loaded
			if (currentLoadedPageRef.current === page && transactions.length > 0)
				return;

			const offset = (page - 1) * pageSize;

			fetchingRef.current = true;
			setLoadingMore(true);

			try {
				const { transactions: backendTxs, totalCount: backendTotalCount } =
					await fetchTransactionsFromBackend(toUsd, {
						limit: pageSize,
						offset,
						contractAddress,
					});
				setTotalCount(backendTotalCount);

				const newTxs: DashboardTransaction[] = backendTxs.map(
					(tx: BackendTransaction) => ({
						id: tx.id,
						type: tx.type,
						amount: tx.amount,
						fee: tx.fee,
						asset: tx.asset,
						amount_usd: tx.amount_usd,
						date: tx.date,
						tx_hash: tx.tx_hash,
					}),
				);

				// Replace transactions with just this page's data (not merge)
				// The component will display from index 0, so we reset to show just this page
				setTransactions(newTxs);
				prevTxIdsRef.current = new Set(newTxs.map((t) => t.id));
				currentLoadedPageRef.current = page;
				backendOffsetRef.current = offset + backendTxs.length;
				setHasMoreToScan(backendOffsetRef.current < backendTotalCount);
			} finally {
				fetchingRef.current = false;
				setLoadingMore(false);
			}
		},
		[address, contractAddress, transactions.length, toUsd, pageSize],
	);

	// Reset state when wallet or contract filter changes
	const prevAddressRef = useRef<Address | undefined>(undefined);
	const prevContractRef = useRef<string | undefined>(undefined);
	useEffect(() => {
		const normalizedContract = contractAddress?.toLowerCase();
		if (
			prevAddressRef.current === address &&
			prevContractRef.current === normalizedContract
		) {
			return;
		}
		setTransactions([]);
		hasLoadedRef.current = false;
		prevTxIdsRef.current = new Set();
		backendOffsetRef.current = 0;
		currentLoadedPageRef.current = 1;
		setHasMoreToScan(false);
		setTotalCount(null);
		setLoading(false);
		setLoadingMore(false);
		fetchingRef.current = false;
		prevAddressRef.current = address;
		prevContractRef.current = normalizedContract;
	}, [address, contractAddress]);

	return {
		transactions,
		loading,
		loadingMore,
		hasMoreToScan,
		totalCount,
		newTxIds,
		fetchTransactions,
		loadMoreTransactions,
		loadPage,
		setTransactions,
		setHasMoreToScan,
		setNewTxIds,
	};
}
