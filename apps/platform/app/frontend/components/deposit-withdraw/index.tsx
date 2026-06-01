"use client";

import { useAccount } from "wagmi";
import type {
	DepositWithdrawTranslations,
	ErrorTranslations,
} from "@/lib/types";
import {
	type ErnTokenAddresses,
	type ErnVaultAddresses,
	useNetworkCheck,
} from "@/onchain";
import { DepositCard, type TransactionCompletedDetails } from "./deposit-card";
import { NetworkMismatchBanner } from "./network-banner";
import { WithdrawCard } from "./withdraw-card";

interface DepositWithdrawProps {
	translations: DepositWithdrawTranslations;
	errorTranslations: ErrorTranslations;
	vaultAddresses: ErnVaultAddresses;
	tokenAddresses: ErnTokenAddresses;
	onTransactionComplete?: (details: TransactionCompletedDetails) => void;
}

/**
 * Main deposit/withdraw component
 * Expects to be wrapped in a VaultProvider by the parent
 */
export function DepositWithdraw({
	translations,
	errorTranslations,
	vaultAddresses,
	tokenAddresses,
	onTransactionComplete,
}: DepositWithdrawProps) {
	const { isConnected } = useAccount();
	const {
		isWrongNetwork,
		expectedChainName,
		switchToCorrectNetwork,
		isSwitching,
	} = useNetworkCheck();

	return (
		<div>
			{/* Network mismatch warning */}
			{isConnected && isWrongNetwork && (
				<NetworkMismatchBanner
					expectedNetwork={expectedChainName}
					onSwitch={switchToCorrectNetwork}
					isSwitching={isSwitching}
					translations={{
						wrong_network: translations.transaction.wrong_network,
						wrong_network_description:
							translations.transaction.wrong_network_description,
						switch_network: translations.transaction.switch_network,
					}}
				/>
			)}

			<div className="grid gap-4 sm:grid-cols-2">
				<DepositCard
					translations={translations}
					errorTranslations={errorTranslations}
					vaultAddresses={vaultAddresses}
					tokenAddresses={tokenAddresses}
					onTransactionComplete={onTransactionComplete}
				/>
				<WithdrawCard
					translations={translations}
					errorTranslations={errorTranslations}
					vaultAddresses={vaultAddresses}
					onTransactionComplete={onTransactionComplete}
				/>
			</div>
		</div>
	);
}

export { ConnectWalletOverlay } from "./connect-overlay";
// Re-export components for flexibility
export { DepositCard, type TransactionCompletedDetails } from "./deposit-card";
export { NetworkMismatchBanner } from "./network-banner";
export { WithdrawCard } from "./withdraw-card";
