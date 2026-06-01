/**
 * Contract error to i18n key mapping
 * Maps Solidity custom errors and common RPC errors to translation keys
 *
 * Translation keys are resolved by the UI using translations passed from Rails.
 * See config/locales/en.yml under `errors:` for the actual messages.
 */

// Known contract error signatures from Ern.sol -> i18n keys
const CONTRACT_ERROR_KEYS: Record<string, string> = {
	// Ern contract errors
	TokensAreLocked: "tokens_are_locked",
	AmountCannotBeZero: "amount_cannot_be_zero",
	InsufficientAllowance: "insufficient_allowance",
	NoYieldToClaim: "no_yield_to_claim",
	AddressCannotBeZero: "address_cannot_be_zero",
	TransferLocked: "transfer_locked",
	FeeTooHigh: "fee_too_high",
	HarvestConditionsNotMet: "harvest_conditions_not_met",
	HarvestCooldownNotMet: "harvest_cooldown_not_met",
	HarvestingNotAllowed: "harvesting_not_allowed",

	// V2 vault errors
	ZeroAmount: "zero_amount",
	ZeroAddress: "zero_address",
	InsufficientBalance: "insufficient_balance",
	InvalidProvider: "invalid_provider",
	InvalidRewardDuration: "invalid_reward_duration",
	DuplicateProvider: "duplicate_provider",
	InvalidAllocations: "invalid_allocations",
	NotHarvester: "not_harvester",
	ZeroMinRate: "zero_min_rate",
	HarvestSlippage: "harvest_slippage",
	NothingToRebalance: "nothing_to_rebalance",
	ConservationFailed: "conservation_failed",
	AllocationExceedsMax: "allocation_exceeds_max",
	RebalanceCooldown: "rebalance_cooldown",
	InvalidCooldown: "invalid_cooldown",
	RouterNotApproved: "router_not_approved",
	DriftNotReduced: "drift_not_reduced",
	SameProvider: "same_provider",
	IndexOutOfBounds: "index_out_of_bounds",
	AllocationOutsideMargin: "allocation_outside_margin",
	InvalidMargin: "invalid_margin",
	ProviderAlreadyPaused: "provider_already_paused",
	ProviderNotPaused: "provider_not_paused",
	ProviderAlreadyExited: "provider_already_exited",
	CannotExitHodlProvider: "cannot_exit_hodl_provider",
	CannotPauseHodlProvider: "cannot_pause_hodl_provider",
	UnauthorizedRescue: "unauthorized_rescue",

	// ERC20 errors
	ERC20InsufficientBalance: "erc20_insufficient_balance",
	ERC20InsufficientAllowance: "erc20_insufficient_allowance",
	ERC20InvalidApprover: "erc20_invalid_approver",
	ERC20InvalidReceiver: "erc20_invalid_receiver",
	ERC20InvalidSender: "erc20_invalid_sender",
	ERC20InvalidSpender: "erc20_invalid_spender",
};

// Common wallet/RPC error patterns -> i18n keys
const WALLET_ERROR_PATTERNS: Array<{ pattern: RegExp; key: string }> = [
	// User rejected
	{ pattern: /user rejected/i, key: "user_rejected" },
	{ pattern: /user denied/i, key: "user_rejected" },
	{ pattern: /rejected the request/i, key: "user_rejected" },
	{ pattern: /cancelled/i, key: "user_rejected" },

	// Insufficient funds for gas
	{ pattern: /insufficient funds/i, key: "insufficient_gas" },
	{ pattern: /gas required exceeds/i, key: "transaction_would_fail" },

	// Network errors
	{ pattern: /network/i, key: "network_error" },
	{ pattern: /disconnected/i, key: "wallet_disconnected" },
	{ pattern: /timeout/i, key: "request_timeout" },

	// Nonce issues
	{ pattern: /nonce/i, key: "nonce_conflict" },

	// Chain mismatch
	{ pattern: /chain.*mismatch/i, key: "wrong_network" },
	{ pattern: /wrong.*chain/i, key: "wrong_network" },

	// Simulation failed
	{ pattern: /simulation failed/i, key: "simulation_failed" },
	{ pattern: /execution reverted/i, key: "simulation_failed" },
];

/**
 * Extract error name from various error formats
 */
function extractErrorName(error: unknown): string | null {
	if (!error) return null;

	// Handle viem ContractFunctionExecutionError
	if (typeof error === "object" && error !== null) {
		const err = error as Record<string, unknown>;

		// Check for cause chain (viem errors)
		if (err.cause && typeof err.cause === "object") {
			const cause = err.cause as Record<string, unknown>;

			// ContractFunctionRevertedError has data.errorName
			if (cause.data && typeof cause.data === "object") {
				const data = cause.data as Record<string, unknown>;
				if (typeof data.errorName === "string") {
					return data.errorName;
				}
			}

			// Recurse into cause
			const nestedName = extractErrorName(cause);
			if (nestedName) return nestedName;
		}

		// Direct errorName
		if (typeof err.errorName === "string") {
			return err.errorName;
		}

		// Check shortMessage or message for error name pattern
		const message = (err.shortMessage || err.message || "") as string;
		const match = message.match(/error:\s*(\w+)/i);
		if (match) return match[1];
	}

	return null;
}

/**
 * Get raw error message string from various error formats
 */
function getRawErrorMessage(error: unknown): string {
	if (!error) return "";

	if (typeof error === "string") return error;

	if (error instanceof Error) {
		// Prefer shortMessage for viem errors
		if ("shortMessage" in error && typeof error.shortMessage === "string") {
			return error.shortMessage;
		}
		return error.message;
	}

	if (typeof error === "object" && error !== null) {
		const err = error as Record<string, unknown>;
		if (typeof err.shortMessage === "string") return err.shortMessage;
		if (typeof err.message === "string") return err.message;
	}

	return "";
}

/**
 * Get the i18n translation key for a contract/wallet error
 * Returns a key that should be looked up in the `errors` namespace of translations
 *
 * @example
 * const key = getErrorKey(error) // 'tokens_are_locked'
 * const message = translations.errors[key] // 'Your funds are locked for 48 hours...'
 */
export function getErrorKey(error: unknown): string {
	// Try to extract contract error name
	const errorName = extractErrorName(error);
	if (errorName && CONTRACT_ERROR_KEYS[errorName]) {
		return CONTRACT_ERROR_KEYS[errorName];
	}

	// Get raw error message string
	const message = getRawErrorMessage(error);

	// Check against wallet error patterns
	for (const { pattern, key } of WALLET_ERROR_PATTERNS) {
		if (pattern.test(message)) {
			return key;
		}
	}

	// Return generic fallback key
	if (message.length > 100) {
		return "transaction_failed";
	}

	return "unknown";
}

/**
 * Check if error is retryable (user can try again)
 */
export function isRetryableError(error: unknown): boolean {
	const key = getErrorKey(error);

	// Non-retryable errors
	const nonRetryable = ["fee_too_high", "harvesting_not_allowed"];

	return !nonRetryable.includes(key);
}

/**
 * Check if error is a user rejection
 */
export function isUserRejection(error: unknown): boolean {
	return getErrorKey(error) === "user_rejected";
}

/**
 * Error translations type for TypeScript
 * This should match the structure in config/locales/en.yml under `errors:`
 */
export interface ErrorTranslations {
	tokens_are_locked: string;
	amount_cannot_be_zero: string;
	insufficient_allowance: string;
	no_yield_to_claim: string;
	address_cannot_be_zero: string;
	transfer_locked: string;
	fee_too_high: string;
	harvest_conditions_not_met: string;
	harvest_cooldown_not_met: string;
	harvesting_not_allowed: string;
	vault_insufficient_balance: string;
	erc20_insufficient_balance: string;
	erc20_insufficient_allowance: string;
	erc20_invalid_approver: string;
	erc20_invalid_receiver: string;
	erc20_invalid_sender: string;
	erc20_invalid_spender: string;
	user_rejected: string;
	insufficient_gas: string;
	transaction_would_fail: string;
	network_error: string;
	wallet_disconnected: string;
	request_timeout: string;
	nonce_conflict: string;
	wrong_network: string;
	simulation_failed: string;
	unknown: string;
	transaction_failed: string;
}

/**
 * Helper to get translated error message
 * Use this when you have access to translations
 */
export function getTranslatedError(
	error: unknown,
	translations: ErrorTranslations,
): string {
	const key = getErrorKey(error) as keyof ErrorTranslations;
	return translations[key] || translations.unknown;
}

/**
 * Create a standardized error result object
 */
export function createTransactionError(error: unknown): {
	key: string;
	retryable: boolean;
	isRejection: boolean;
} {
	return {
		key: getErrorKey(error),
		retryable: isRetryableError(error),
		isRejection: isUserRejection(error),
	};
}
