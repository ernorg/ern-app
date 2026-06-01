import { Head, router, usePage } from "@inertiajs/react";
import { useCallback, useEffect, useRef, useState } from "react";
import { ConnectWalletBanner } from "@/components/connect-wallet-banner";
import {
	DepositWithdraw,
	type TransactionCompletedDetails,
} from "@/components/deposit-withdraw";
import { MetricsCards } from "@/components/metrics-cards";
import {
	type OptimisticTransaction,
	TransactionHistory,
} from "@/components/transaction-history";
import { useWallet } from "@/components/wallet-context";
import Layout from "@/layouts/app-layout";
import type { DashboardTranslations } from "@/lib/types";
import { useAddresses } from "@/onchain";
import { VaultProvider } from "@/onchain/vault-context";

interface LifetimeEarnings {
	total_wbtc_earned: number;
	usd_value: number;
}

interface DashboardProps {
	lifetimeEarnings: LifetimeEarnings;
	translations: DashboardTranslations;
	yieldFeePercentage?: number;
	txHistoryPageSize?: number;
	[key: string]: unknown;
}

export default function Dashboard() {
	const {
		lifetimeEarnings,
		translations,
		yieldFeePercentage,
		txHistoryPageSize = 10,
	} = usePage<DashboardProps>().props;
	const { wallet } = useWallet();
	const { tokenAddresses, vaultAddresses } = useAddresses();
	const previousWalletRef = useRef<string | null>(null);
	const [optimisticTransaction, setOptimisticTransaction] =
		useState<OptimisticTransaction | null>(null);

	// Reload page data when a new wallet connects
	useEffect(() => {
		const currentAddress = wallet?.address ?? null;

		// Skip on initial mount (no previous wallet to compare)
		if (previousWalletRef.current === null && currentAddress === null) {
			return;
		}

		// Check if wallet actually changed (case-insensitive for addresses)
		const previousLower = previousWalletRef.current?.toLowerCase();
		const currentLower = currentAddress?.toLowerCase();

		if (previousLower !== currentLower) {
			// Update ref before reloading
			previousWalletRef.current = currentAddress;

			// Only reload when a new wallet connects, not on disconnect.
			// On disconnect, wallet-sync.tsx clears auth and updates the CSRF token
			// asynchronously — reloading here would race and use the stale token.
			if (currentAddress !== null) {
				router.reload({ only: ["lifetimeEarnings"] });
			}
		}
	}, [wallet?.address]);

	// Handle transaction completion: show optimistic update immediately
	const handleTransactionComplete = useCallback(
		(details: TransactionCompletedDetails) => {
			setOptimisticTransaction({
				type: details.type,
				amount: details.amount,
				asset: details.asset,
				txHash: details.txHash,
				claimTransaction: details.claimTransaction,
			});
		},
		[],
	);

	return (
		<Layout translations={translations}>
			<Head title={translations.page.title} />
			<ConnectWalletBanner
				translations={translations.page.connect_banner}
				connectLabel={translations.navigation.connect_wallet}
			/>
			<VaultProvider
				vaultAddresses={vaultAddresses}
				tokenAddresses={tokenAddresses}
			>
				<MetricsCards
					lifetimeEarnings={{
						totalWbtcEarned: lifetimeEarnings.total_wbtc_earned,
						usdValue: lifetimeEarnings.usd_value,
					}}
					translations={{
						metrics: translations.components.metrics,
						current_apy: translations.components.current_apy,
					}}
					yieldFeePercentage={yieldFeePercentage}
				/>
				<DepositWithdraw
					translations={translations.components.deposit_withdraw}
					errorTranslations={translations.errors}
					vaultAddresses={vaultAddresses}
					tokenAddresses={tokenAddresses}
					onTransactionComplete={handleTransactionComplete}
				/>
			</VaultProvider>
			<TransactionHistory
				translations={translations.components.transaction_history}
				pageSize={txHistoryPageSize ?? 10}
				optimisticTransaction={optimisticTransaction}
			/>
		</Layout>
	);
}
