"use client";

import { Wallet } from "@phosphor-icons/react";
import { ConnectButton } from "@/components/connect-button";

interface ConnectWalletOverlayProps {
	/** Prompt text to display */
	prompt: string;
	/** Button label text */
	buttonLabel: string;
}

/**
 * Overlay shown when wallet is not connected
 * Displays a prompt and connect button
 */
export function ConnectWalletOverlay({
	prompt,
	buttonLabel,
}: ConnectWalletOverlayProps) {
	return (
		<div className="flex flex-col items-center justify-center space-y-4 py-6">
			<div className="rounded-full bg-muted p-3">
				<Wallet className="size-6 text-muted-foreground" />
			</div>
			<p className="max-w-[200px] text-center text-sm text-muted-foreground">
				{prompt}
			</p>
			<ConnectButton label={buttonLabel} />
		</div>
	);
}
