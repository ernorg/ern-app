import { useCallback, useEffect, useRef, useState } from "react";
import type { Address, Hash } from "viem";
import {
	useAccount,
	usePublicClient,
	useWaitForTransactionReceipt,
} from "wagmi";
import { useWriteErc20Approve } from "@/wagmi.generated";
import { getErrorKey, isRetryableError, isUserRejection } from "../errors";
import type { TransactionState } from "../types";

const LOG_PREFIX = "[TxFlow]";

function logState(message: string, data?: Record<string, unknown>) {
	if (data) {
		console.log(`${LOG_PREFIX} ${message}`, data);
	} else {
		console.log(`${LOG_PREFIX} ${message}`);
	}
}

function logError(message: string, error: unknown) {
	console.error(`${LOG_PREFIX} ${message}`, error);
}

async function recoverRevertError(
	publicClient: NonNullable<ReturnType<typeof usePublicClient>>,
	hash: Hash,
	blockNumber?: bigint,
): Promise<unknown | null> {
	try {
		const tx = await publicClient.getTransaction({ hash });
		if (!tx.to || !tx.input) return null;

		try {
			await publicClient.call({
				account: tx.from,
				to: tx.to,
				data: tx.input,
				value: tx.value,
				blockNumber:
					typeof blockNumber === "bigint" && blockNumber > 0n
						? blockNumber - 1n
						: undefined,
			});
			return null;
		} catch (callError) {
			return callError;
		}
	} catch (error) {
		logError("Could not recover revert error", error);
		return null;
	}
}

/**
 * Configuration for a transaction that may require approval
 */
interface TransactionConfig {
	/** Token address for approval (if needed) */
	tokenAddress?: Address;
	/** Spender address for approval (vault contract) */
	spenderAddress?: Address;
	/** Current allowance */
	currentAllowance?: bigint;
	/** Amount needed for the transaction */
	requiredAmount?: bigint;
}

/**
 * Hook return type
 */
interface UseTransactionFlowReturn {
	/** Current transaction state */
	state: TransactionState;
	/** Error translation key (for i18n) */
	errorKey: string | null;
	/** Whether the error is retryable */
	isRetryable: boolean;
	/** Start the transaction flow (will check allowance first if configured) */
	execute: (
		config: TransactionConfig,
		onExecute: () => Promise<Hash | Hash[]>,
	) => Promise<void>;
	/** Reset to idle state */
	reset: () => void;
	/** Current transaction hash (if any) */
	hash: Hash | undefined;
	/** Whether transaction is pending (any non-idle, non-success, non-error state) */
	isPending: boolean;
	/** Whether waiting for user signature */
	isWaitingSignature: boolean;
	/** Whether waiting for confirmation */
	isConfirming: boolean;
	/** Whether transaction succeeded */
	isSuccess: boolean;
	/** Whether transaction failed */
	isError: boolean;
}

/**
 * Hook to manage multi-step transaction flows with approval
 *
 * Implements the state machine:
 * Idle -> [WaitingApprovalSign -> WaitingApprovalConfirm] -> WaitingSign -> WaitingConfirm -> Success
 *
 * The approval steps are only executed if the current allowance is less than the required amount.
 * Errors can occur at any step and are retryable.
 */
export function useTransactionFlow(): UseTransactionFlowReturn {
	const { isConnected } = useAccount();
	const publicClient = usePublicClient();
	const [state, setState] = useState<TransactionState>({ status: "idle" });
	const [transactionHash, setTransactionHash] = useState<Hash | undefined>();
	const [errorKey, setErrorKey] = useState<string | null>(null);
	const [isRetryable, setIsRetryable] = useState(false);

	// Track mounted state to prevent state updates after unmount
	const mountedRef = useRef(true);
	useEffect(() => {
		mountedRef.current = true;
		return () => {
			mountedRef.current = false;
		};
	}, []);

	// Approval write hook
	const { writeContractAsync: approveAsync } = useWriteErc20Approve();

	// Wait for transaction receipt
	const { data: receipt, isLoading: isWaitingReceipt } =
		useWaitForTransactionReceipt({
			hash: transactionHash,
			query: {
				enabled: !!transactionHash,
			},
		});

	// Handle errors consistently
	const handleError = useCallback((error: unknown) => {
		const key = getErrorKey(error);
		const retryable = isRetryableError(error);

		logError("Error", error);

		setErrorKey(key);
		setIsRetryable(retryable);
		setState({
			status: "error",
			error: error instanceof Error ? error : new Error(String(error)),
			retryable,
		});
	}, []);

	/**
	 * Execute the transaction flow.
	 *
	 * Steps:
	 * 1. Validate prerequisites (wallet connected, public client available)
	 * 2. Reset state (clear errors, hash, retryable flag)
	 * 3. Check if token approval is needed (allowance < required amount)
	 * 4. If approval needed:
	 *    4a. Request user signature for approval transaction
	 *    4b. Wait for approval transaction to be confirmed on-chain
	 * 5. Request user signature for the main transaction
	 * 6. Wait for main transaction to be confirmed on-chain
	 * 7. Verify transaction succeeded (not reverted) and update state
	 */
	const execute = useCallback(
		async (
			config: TransactionConfig,
			onExecute: () => Promise<Hash | Hash[]>,
		): Promise<void> => {
			logState("Execute started", {
				requiredAmount: config.requiredAmount?.toString(),
				currentAllowance: config.currentAllowance?.toString(),
			});

			// Step 1: Validate prerequisites
			if (!isConnected) {
				handleError(new Error("Wallet not connected"));
				return;
			}

			if (!publicClient) {
				handleError(new Error("Public client not available"));
				return;
			}

			try {
				// Step 2: Reset state for new transaction attempt
				setErrorKey(null);
				setIsRetryable(false);
				setTransactionHash(undefined);

				// Step 3: Check if token approval is needed
				// Approval is required when the current allowance is less than the amount
				// the user wants to spend in the transaction
				const needsApproval =
					config.tokenAddress &&
					config.spenderAddress &&
					config.requiredAmount !== undefined &&
					config.currentAllowance !== undefined &&
					config.currentAllowance < config.requiredAmount;

				logState("Needs approval", { needsApproval });

				// Step 4: Handle approval flow (if needed)
				if (
					needsApproval &&
					config.tokenAddress &&
					config.spenderAddress &&
					config.requiredAmount !== undefined
				) {
					// Step 4a: Request user signature for approval transaction
					if (!mountedRef.current) return;
					logState("Waiting for approval signature");
					setState({ status: "waiting-approval-signature" });

					try {
						const approvalHash = await approveAsync({
							address: config.tokenAddress,
							args: [config.spenderAddress, config.requiredAmount],
						});

						logState("Approval signed", { hash: approvalHash });

						// Step 4b: Wait for approval transaction to be confirmed on-chain
						if (!mountedRef.current) return;
						setState({
							status: "waiting-approval-confirmation",
							hash: approvalHash,
						});

						await publicClient.waitForTransactionReceipt({
							hash: approvalHash,
						});
						logState("Approval confirmed");
					} catch (approvalError) {
						// User rejected the approval - reset to idle state
						if (isUserRejection(approvalError)) {
							logState("User rejected approval");
							if (mountedRef.current) setState({ status: "idle" });
							return;
						}
						throw approvalError;
					}
				}

				// Step 5: Request user signature for the main transaction(s)
				if (!mountedRef.current) return;
				logState("Waiting for transaction signature");
				setState({ status: "waiting-signature" });

				const result = await onExecute();
				const hashes = Array.isArray(result) ? result : [result];

				if (hashes.length === 0) {
					logError("onExecute returned no transaction hashes", { result });
					handleError(new Error("No transaction hashes returned"));
					return;
				}

				const primaryHash = hashes[0];
				logState("Transaction signed", {
					hash: primaryHash,
					count: hashes.length,
				});

				// Step 6: Wait for all transactions to be confirmed on-chain
				// We await directly instead of relying on useWaitForTransactionReceipt,
				// which can fail to update state when the hash changes rapidly
				if (!mountedRef.current) return;
				setState({ status: "waiting-confirmation", hash: primaryHash });
				setTransactionHash(primaryHash);

				const receipts = await Promise.all(
					hashes.map((h) =>
						publicClient.waitForTransactionReceipt({ hash: h }),
					),
				);

				// Step 7: Verify all transactions succeeded and update final state
				if (!mountedRef.current) return;
				const revertedIndex = receipts.findIndex(
					(r) => r.status === "reverted",
				);
				if (revertedIndex >= 0) {
					const revertedHash = hashes[revertedIndex];
					const revertedReceipt = receipts[revertedIndex];
					logState("Transaction reverted", {
						hash: primaryHash,
						revertedHash,
						revertedIndex,
					});
					const recoveredError = await recoverRevertError(
						publicClient,
						revertedHash,
						revertedReceipt?.blockNumber,
					);
					handleError(
						recoveredError ??
							new Error(
								`execution reverted (tx ${revertedIndex + 1}/${hashes.length}: ${revertedHash})`,
							),
					);
					return;
				}
				logState("Transaction confirmed", { hash: primaryHash });
				setState({ status: "success", hash: primaryHash });
			} catch (error) {
				// User rejected the transaction - reset to idle state
				if (isUserRejection(error)) {
					logState("User rejected transaction");
					if (mountedRef.current) setState({ status: "idle" });
					return;
				}
				if (mountedRef.current) handleError(error);
			}
		},
		[isConnected, publicClient, approveAsync, handleError],
	);

	// Reset to idle state
	const reset = useCallback(() => {
		setState({ status: "idle" });
		setTransactionHash(undefined);
		setErrorKey(null);
		setIsRetryable(false);
	}, []);

	useEffect(() => {
		if (!receipt || !transactionHash) return;
		if (state.status === "error" || state.status === "success") return;

		if (receipt.status === "reverted") {
			logState("Transaction reverted", { hash: transactionHash });
			handleError(new Error("execution reverted"));
			return;
		}
		logState("Transaction confirmed", { hash: transactionHash });
		setState({ status: "success", hash: transactionHash });
	}, [receipt, transactionHash, state.status, handleError]);

	// Derive boolean states for convenience
	const isPending =
		state.status !== "idle" &&
		state.status !== "success" &&
		state.status !== "error";

	const isWaitingSignature =
		state.status === "waiting-approval-signature" ||
		state.status === "waiting-signature";

	const isConfirming =
		state.status === "waiting-approval-confirmation" ||
		state.status === "waiting-confirmation" ||
		isWaitingReceipt;

	const isSuccess = state.status === "success";

	const isError = state.status === "error";

	return {
		state,
		errorKey,
		isRetryable,
		execute,
		reset,
		hash: transactionHash,
		isPending,
		isWaitingSignature,
		isConfirming,
		isSuccess,
		isError,
	};
}

/**
 * Transaction flow translations type
 * These should be passed from Rails via Inertia props
 */
export interface TransactionFlowTranslations {
	checking: string;
	approve: string;
	confirm_in_wallet: string;
	processing: string;
	deposited: string;
	withdrawn: string;
	claimed: string;
	try_again: string;
}
