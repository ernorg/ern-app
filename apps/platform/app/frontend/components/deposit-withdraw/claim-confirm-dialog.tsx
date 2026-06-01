"use client";

import {
	AlertDialog,
	AlertDialogAction,
	AlertDialogCancel,
	AlertDialogContent,
	AlertDialogDescription,
	AlertDialogFooter,
	AlertDialogHeader,
	AlertDialogTitle,
} from "ui";
import type { ConfirmClaimTranslations } from "@/lib/types";

type Action = "deposit" | "withdraw";

interface ClaimConfirmDialogProps {
	open: boolean;
	onOpenChange: (open: boolean) => void;
	onConfirm: () => void;
	action: Action;
	asset: string;
	wbtcAmount: string;
	translations: ConfirmClaimTranslations;
	feeInfo?: {
		timeRemaining: string; // Format: "2h 30m" (always includes hours and minutes)
	};
	showRewardsDescription?: boolean; // Whether to show the wBTC rewards description paragraph
}

/**
 * Confirmation dialog shown before deposits/withdrawals that would auto-claim wBTC.
 * Only displayed when the user has claimable wBTC > 0.
 */
export function ClaimConfirmDialog({
	open,
	onOpenChange,
	onConfirm,
	action,
	asset,
	wbtcAmount,
	translations,
	feeInfo,
	showRewardsDescription = true,
}: ClaimConfirmDialogProps) {
	const actionLabel =
		action === "deposit"
			? translations.action_deposit
			: translations.action_withdraw;

	// Parse description and render wBTC amount in bold
	const descriptionParts = translations.description
		.replaceAll("%{asset}", asset)
		.replaceAll("%{action}", actionLabel)
		.split("%{wbtc_amount}");

	return (
		<AlertDialog open={open} onOpenChange={onOpenChange}>
			<AlertDialogContent>
				<AlertDialogHeader>
					<AlertDialogTitle>Disclaimer</AlertDialogTitle>
					<AlertDialogDescription>
						{feeInfo && (
							<span className="mb-3 block">
								Withdrawals during the first 48h of depositing incur a 0.1% fee.
								Afterwards, withdrawals are free. Time remaining:{" "}
								<span className="font-bold">{feeInfo.timeRemaining}</span>
							</span>
						)}
						{showRewardsDescription &&
							(descriptionParts.length > 1 ? (
								<>
									{descriptionParts[0]}
									<span className="font-bold">{wbtcAmount}</span>
									{descriptionParts[1]}
								</>
							) : (
								translations.description
									.replaceAll("%{asset}", asset)
									.replaceAll("%{action}", actionLabel)
									.replaceAll("%{wbtc_amount}", wbtcAmount)
							))}
					</AlertDialogDescription>
				</AlertDialogHeader>
				<AlertDialogFooter>
					<AlertDialogCancel>{translations.cancel}</AlertDialogCancel>
					<AlertDialogAction onClick={onConfirm}>
						{translations.confirm}
					</AlertDialogAction>
				</AlertDialogFooter>
			</AlertDialogContent>
		</AlertDialog>
	);
}
