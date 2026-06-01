"use client";

import { useAccount } from "wagmi";
import { ConnectButton } from "@/components/connect-button";

interface ConnectWalletBannerTranslations {
	title: string;
	description: string;
}

interface ConnectWalletBannerProps {
	translations: ConnectWalletBannerTranslations;
	connectLabel: string;
}

/**
 * Prominent banner shown at top of dashboard when wallet is not connected
 * Aspirational messaging to invite users into the journey
 */
export function ConnectWalletBanner({
	translations,
	connectLabel,
}: ConnectWalletBannerProps) {
	const { isConnected } = useAccount();

	if (isConnected) return null;

	return (
		<div className="mb-6 flex flex-col items-center gap-4 rounded-xl bg-muted/30 px-6 py-6 text-center sm:py-8">
			<div className="space-y-2">
				<h2 className="text-lg font-semibold text-foreground sm:text-xl">
					{translations.title}
				</h2>
				<p className="text-sm text-muted-foreground sm:text-base">
					{translations.description}
				</p>
			</div>
			<ConnectButton label={connectLabel} />
		</div>
	);
}
