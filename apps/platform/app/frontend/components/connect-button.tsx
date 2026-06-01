"use client";

import { CaretDown } from "@phosphor-icons/react";
import { useAppKit } from "@reown/appkit/react";
import { Button } from "ui";
import { useAccount } from "wagmi";
import type { NavigationTranslations } from "@/lib/types";
import { cn } from "@/lib/utils";
import { useNetworkCheck } from "@/onchain/hooks/use-network-check";

interface ConnectButtonProps {
	translations?: Pick<NavigationTranslations, "connect" | "wrong_network">;
	label?: string;
	className?: string;
}

function truncateAddress(address: string): string {
	return `${address.slice(0, 4)}\u2026${address.slice(-4)}`;
}

export function ConnectButton({
	translations,
	label,
	className,
}: ConnectButtonProps) {
	const connectLabel = label ?? translations?.connect ?? "Connect";
	const wrongNetworkLabel = translations?.wrong_network ?? "Wrong network";

	const { open } = useAppKit();
	const { address, isConnected, status } = useAccount();
	const { isWrongNetwork } = useNetworkCheck();

	const ready = status !== "connecting" && status !== "reconnecting";
	const connected = ready && isConnected && !!address;

	return (
		<div
			className={className}
			{...(!ready && {
				"aria-hidden": true,
				style: {
					opacity: 0,
					pointerEvents: "none" as const,
					userSelect: "none" as const,
				},
			})}
		>
			{(() => {
				if (!connected) {
					return (
						<Button
							variant="solid"
							colorScheme="primary"
							onClick={() => open()}
							size="sm"
							className={cn(className, className && "w-full")}
						>
							{connectLabel}
						</Button>
					);
				}

				if (isWrongNetwork) {
					return (
						<Button
							onClick={() => open({ view: "Networks" })}
							variant="solid"
							colorScheme="destructive"
							size="sm"
							className={cn(className, className && "w-full")}
						>
							{wrongNetworkLabel}
						</Button>
					);
				}

				return (
					<Button
						onClick={() => open({ view: "Account" })}
						variant="soft"
						size="sm"
						className={cn(
							"gap-1.5 bg-transparent",
							className,
							className && "w-full",
						)}
					>
						<span className="font-mono text-xs">
							{truncateAddress(address)}
						</span>
						<CaretDown className="size-3 text-muted-foreground" />
					</Button>
				);
			})()}
		</div>
	);
}
