"use client";

import { HandCoins, ShareNetwork } from "@phosphor-icons/react";
import { ReferralCalculatorCard } from "@ui/components/marketing/referral-simulator-section";
import { ShareAndEarnHeroSection } from "@ui/components/marketing/share-and-earn-hero-section";
import { Button } from "@ui/components/ui/button";
import { TokenBTC } from "@web3icons/react";
import { useTranslations } from "next-intl";

export default function ShareAndEarnContent() {
	const t = useTranslations();

	return (
		<ShareAndEarnHeroSection
			eyebrow={t("pages_share_to_earn_hero_eyebrow")}
			headingPrefix={t("pages_share_to_earn_hero_headline_prefix")}
			headingHighlight={t("pages_share_to_earn_hero_headline_highlight")}
			subtext={t("pages_share_to_earn_hero_subtext")}
			actions={
				<Button
					colorScheme="secondary"
					variant="solid"
					size="lg"
					render={
						// biome-ignore lint/a11y/useAnchorContent: content provided by Button
						<a href="https://use.ern.app" />
					}
				>
					{t("pages_share_to_earn_hero_cta")}
				</Button>
			}
			card={
				<ReferralCalculatorCard
					labels={{
						numberOfReferrals: t(
							"pages_share_to_earn_simulator_referrals_label",
						),
						avgDeposit: t("pages_share_to_earn_simulator_avg_deposit_label"),
						yourEarnings: t("pages_share_to_earn_simulator_your_earnings"),
						monthly: t("pages_share_to_earn_simulator_monthly_earnings"),
						weekly: t("pages_share_to_earn_simulator_weekly_earnings"),
					}}
				/>
			}
			steps={[
				{
					title: t("pages_share_to_earn_how_it_works_share_title"),
					description: t("pages_share_to_earn_how_it_works_share_description"),
					icon: (
						<ShareNetwork weight="duotone" className="size-7 text-primary" />
					),
				},
				{
					title: t("pages_share_to_earn_how_it_works_earn_title"),
					description: t("pages_share_to_earn_how_it_works_earn_description"),
					accent: true,
					icon: (
						<TokenBTC size={28} variant="background" className="rounded-full" />
					),
				},
				{
					title: t("pages_share_to_earn_how_it_works_collect_title"),
					description: t(
						"pages_share_to_earn_how_it_works_collect_description",
					),
					icon: <HandCoins weight="duotone" className="size-7 text-primary" />,
				},
			]}
		/>
	);
}
