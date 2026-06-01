import type { Address, Hash } from "viem";

export type ErnVaultAddresses = {
	ernUSDC: Address;
	ernUSDT: Address;
	ernUSDCV2: Address;
	ernUSDTV2: Address;
};

export type ErnTokenAddresses = {
	usdc: Address;
	usdt: Address;
	wbtc: Address;
};

/**
 * Transaction flow states for multi-step transactions (approve -> execute)
 */
export type TransactionState =
	| { status: "idle" }
	| { status: "checking-allowance" }
	| { status: "needs-approval"; requiredAmount: bigint }
	| { status: "waiting-approval-signature" }
	| { status: "waiting-approval-confirmation"; hash: Hash }
	| { status: "ready" }
	| { status: "waiting-signature" }
	| { status: "waiting-confirmation"; hash: Hash }
	| { status: "success"; hash: Hash }
	| { status: "error"; error: Error; retryable: boolean };

/**
 * Simplified status for UI display
 */
export type TransactionStatus =
	| "idle"
	| "pending"
	| "confirming"
	| "success"
	| "error";

/**
 * Helper to get simplified status from full state
 */
export function getSimplifiedStatus(
	state: TransactionState,
): TransactionStatus {
	switch (state.status) {
		case "idle":
			return "idle";
		case "checking-allowance":
		case "needs-approval":
		case "waiting-approval-signature":
		case "waiting-signature":
		case "ready":
			return "pending";
		case "waiting-approval-confirmation":
		case "waiting-confirmation":
			return "confirming";
		case "success":
			return "success";
		case "error":
			return "error";
	}
}

/**
 * Vault user position data
 */
export interface VaultPosition {
	/** User's vault token balance (shares) */
	balance: bigint;
	/** User's claimable yield in wBTC */
	claimableYield: bigint;
	/** Whether the user is locked (cannot withdraw without fee) */
	isLocked: boolean;
	/** Timestamp when the lock expires (0 if not locked) */
	unlockTime: bigint;
	/** Whether the user is hard locked (cannot withdraw at all) */
	isHardLocked: boolean;
}

/**
 * Vault global state
 */
export interface VaultState {
	/** Total assets in the vault */
	totalAssets: bigint;
	/** Total supply of vault tokens */
	totalSupply: bigint;
	/** Withdraw fee in basis points (when locked) */
	withdrawFee: bigint;
	/** Lock period in seconds */
	lockPeriod: bigint;
}

/**
 * Token balance with allowance
 */
export interface TokenBalance {
	/** Token balance in wallet */
	balance: bigint;
	/** Allowance for spender */
	allowance: bigint;
	/** Token decimals */
	decimals: number;
}

/**
 * Applicable fee calculation result
 */
export interface ApplicableFee {
	/** Amount after fee deduction */
	amountAfterFee: bigint;
	/** Fee amount */
	feeAmount: bigint;
}

/**
 * Asset types supported by the protocol
 */
export type AssetType = "USDC" | "USDT" | "wBTC";

/**
 * Deposit/Withdraw action type
 */
export type ActionType = "deposit" | "withdraw" | "claim";

/**
 * Format bigint with decimals to human-readable string with comma separators
 */
export function formatTokenAmount(
	amount: bigint,
	decimals: number,
	maxDecimals: number = 2,
): string {
	const divisor = BigInt(10 ** decimals);
	const whole = amount / divisor;
	const remainder = amount % divisor;

	// Format whole part with comma separators
	const wholeFormatted = Number(whole).toLocaleString("en-US");

	if (remainder === 0n) {
		return wholeFormatted;
	}

	const remainderStr = remainder.toString().padStart(decimals, "0");
	const trimmed = remainderStr.slice(0, maxDecimals).replace(/0+$/, "");

	if (trimmed === "") {
		return wholeFormatted;
	}

	return `${wholeFormatted}.${trimmed}`;
}

/**
 * Format token amount for input fields (no comma separators)
 * @param amount Raw token amount as bigint
 * @param decimals Token decimals
 * @param maxDecimals Maximum decimal places to show (default 6 for precision)
 * @returns Raw numeric string suitable for input fields
 */
export function formatTokenAmountForInput(
	amount: bigint,
	decimals: number,
	maxDecimals: number = 6,
): string {
	const divisor = BigInt(10 ** decimals);
	const whole = amount / divisor;
	const remainder = amount % divisor;

	if (remainder === 0n) {
		return whole.toString();
	}

	const remainderStr = remainder.toString().padStart(decimals, "0");
	const trimmed = remainderStr.slice(0, maxDecimals).replace(/0+$/, "");

	if (trimmed === "") {
		return whole.toString();
	}

	return `${whole}.${trimmed}`;
}

/**
 * Parse formatted number string to float (removes commas)
 * Useful for converting display-formatted amounts back to numbers
 */
export function parseFormattedNumber(str: string): number {
	return parseFloat(str.replace(/,/g, ""));
}

/**
 * Parse human-readable amount to bigint with decimals
 * Handles comma-separated numbers (e.g., "1,000.50")
 */
export function parseTokenAmount(amount: string, decimals: number): bigint {
	// Remove commas from formatted numbers
	const cleanAmount = amount.replace(/,/g, "");
	const [whole, fraction = ""] = cleanAmount.split(".");
	const paddedFraction = fraction.padEnd(decimals, "0").slice(0, decimals);
	const combined = whole + paddedFraction;
	return BigInt(combined || "0");
}
