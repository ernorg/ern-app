// Address resolution
export {
	TOKEN_DECIMALS,
	useAddresses,
	type VaultType,
} from "./addresses";
// Error handling
export {
	createTransactionError,
	type ErrorTranslations,
	getErrorKey,
	getTranslatedError,
	isRetryableError,
	isUserRejection,
} from "./errors";
// Hooks
export { useCombinedVaults, useErnVault } from "./hooks/use-ern-vault";
export { useNetworkCheck } from "./hooks/use-network-check";
export {
	useDepositToken,
	useTokenBalance,
	useWalletBalances,
} from "./hooks/use-token-balance";
export {
	type TransactionFlowTranslations,
	useTransactionFlow,
} from "./hooks/use-transaction-flow";
// Types
export {
	type ActionType,
	type ApplicableFee,
	type AssetType,
	type ErnTokenAddresses,
	type ErnVaultAddresses,
	formatTokenAmount,
	formatTokenAmountForInput,
	getSimplifiedStatus,
	parseFormattedNumber,
	parseTokenAmount,
	type TokenBalance,
	type TransactionState,
	type TransactionStatus,
	type VaultPosition,
	type VaultState,
} from "./types";

// Context providers
export { useVaults, VaultProvider } from "./vault-context";
