"use client";

import { SpinnerGap, Warning } from "@phosphor-icons/react";
import { Button } from "ui";

interface NetworkMismatchBannerProps {
	/** Expected network name to display */
	expectedNetwork: string;
	/** Callback to switch network */
	onSwitch: () => void;
	/** Whether switch is in progress */
	isSwitching: boolean;
	/** Translation strings */
	translations: {
		wrong_network: string;
		wrong_network_description: string;
		switch_network: string;
	};
}

/**
 * Banner displayed when user is connected to wrong network
 */
export function NetworkMismatchBanner({
	expectedNetwork,
	onSwitch,
	isSwitching,
	translations,
}: NetworkMismatchBannerProps) {
	return (
		<div className="mb-4 flex items-center justify-between rounded-lg bg-warning/10 p-3">
			<div className="flex items-center gap-2">
				<Warning className="size-4 text-warning" />
				<div>
					<p className="text-sm font-medium text-warning-foreground">
						{translations.wrong_network}
					</p>
					<p className="text-xs text-warning-foreground/80">
						{translations.wrong_network_description.replace(
							"%{network}",
							expectedNetwork,
						)}
					</p>
				</div>
			</div>
			<Button
				size="sm"
				variant="soft"
				onClick={onSwitch}
				disabled={isSwitching}
				className="text-warning-foreground hover:bg-warning/10"
			>
				{isSwitching ? (
					<SpinnerGap className="mr-2 size-3 animate-spin" />
				) : null}
				{translations.switch_network}
			</Button>
		</div>
	);
}
