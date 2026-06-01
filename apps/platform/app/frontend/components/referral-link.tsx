"use client";

import { usePage } from "@inertiajs/react";
import { Check, Copy, ShareNetwork } from "@phosphor-icons/react";
import { useState } from "react";
import { Button, Eyebrow, Text } from "ui";
import { useAccount } from "wagmi";
import { ConnectButton } from "@/components/connect-button";
import { EVENTS, trackEvent } from "@/lib/posthog";
import type { ReferralLinkTranslations, SharedProps } from "@/lib/types";
import { useWallet } from "./wallet-context";

interface ReferralLinkProps {
	translations: ReferralLinkTranslations;
}

export function ReferralLink({ translations }: ReferralLinkProps) {
	const page = usePage<SharedProps>();
	const { isConnected } = useAccount();
	const { wallet } = useWallet();
	const [copied, setCopied] = useState(false);
	const currentLocale = (page.props.current_locale ?? "en").toLowerCase();

	const referralCode = wallet?.referral_code ?? null;
	const origin = typeof window !== "undefined" ? window.location.origin : "";
	const localePrefix = currentLocale === "en" ? "" : `/${currentLocale}`;
	const referralUrl = referralCode
		? `${origin}${localePrefix}/r/${referralCode}`
		: null;

	const handleCopy = async () => {
		if (!referralUrl) return;
		await navigator.clipboard.writeText(referralUrl);
		setCopied(true);
		setTimeout(() => setCopied(false), 2000);

		trackEvent(EVENTS.REFERRAL_LINK_COPIED, {
			referral_code: referralCode,
		});
	};

	const handleShare = async () => {
		if (!referralUrl) return;
		if (navigator.share) {
			trackEvent(EVENTS.REFERRAL_LINK_SHARED, {
				referral_code: referralCode,
				method: "native_share",
			});

			await navigator.share({
				title: translations.share_title,
				text: translations.share_text,
				url: referralUrl,
			});
		} else {
			trackEvent(EVENTS.REFERRAL_LINK_SHARED, {
				referral_code: referralCode,
				method: "copy_fallback",
			});
			handleCopy();
		}
	};

	if (!isConnected) {
		return (
			<div className="rounded-2xl bg-card p-5 sm:p-6">
				<div className="flex flex-col items-center gap-4 py-4">
					<Text size="sm">{translations.connect_prompt}</Text>
					<ConnectButton label={translations.connect_button} />
				</div>
			</div>
		);
	}

	if (!wallet || !referralUrl) {
		return (
			<div className="rounded-2xl bg-card p-5 sm:p-6">
				<div className="flex items-center justify-center py-4">
					<Text size="sm">{translations.loading}</Text>
				</div>
			</div>
		);
	}

	return (
		<div className="rounded-2xl bg-card p-5 sm:p-6">
			<div className="flex flex-col gap-4 sm:flex-row sm:items-end sm:justify-between">
				<div className="min-w-0 flex-1 space-y-2">
					<Eyebrow as="p">{translations.your_magic_link}</Eyebrow>
					<div className="flex items-center gap-2 rounded-lg bg-muted/50 px-3 py-2.5">
						<code className="flex-1 truncate font-mono text-sm text-foreground">
							{referralUrl}
						</code>
						<Button
							variant="ghost"
							size="icon-sm"
							onClick={handleCopy}
							aria-label={copied ? translations.copied : translations.copy_link}
						>
							{copied ? (
								<Check className="size-4 text-success" />
							) : (
								<Copy className="size-4" />
							)}
						</Button>
					</div>
				</div>
				<div className="flex gap-2 sm:shrink-0">
					<Button onClick={handleCopy} variant="soft" size="default">
						{copied ? (
							<Check className="size-4" />
						) : (
							<Copy className="size-4" />
						)}
						<span className="hidden xs:inline">
							{copied ? translations.copied : translations.copy_link}
						</span>
						<span className="xs:hidden">
							{copied ? translations.copied : translations.copy}
						</span>
					</Button>
					<Button
						variant="solid"
						colorScheme="primary"
						onClick={handleShare}
						size="default"
					>
						<ShareNetwork className="size-4" />
						{translations.share}
					</Button>
				</div>
			</div>
		</div>
	);
}
