"use client";

import { Bug, ShieldCheck, Timer } from "@phosphor-icons/react";
import { FaqSection } from "@ui/components/marketing/faq-section";
import { HeroBadge } from "@ui/components/marketing/hero-badge";
import { HeroSection } from "@ui/components/marketing/hero-section";
import { Highlight } from "@ui/components/marketing/highlight";
import type { NewsPost } from "@ui/components/marketing/news-card";
import { NewsFeedSection } from "@ui/components/marketing/news-feed-section";
import { TrustProofSection } from "@ui/components/marketing/trust-proof-section";
import {
	type YieldSimulatorLiveData,
	YieldSimulatorSection,
} from "@ui/components/marketing/yield-simulator-section";
import { Button } from "@ui/components/ui/button";
import { TokenBTC, TokenUSDC, TokenUSDT } from "@web3icons/react";
import { useLocale, useTranslations } from "next-intl";
// Featurebase FAQ contact CTA temporarily disabled.
// import { openMessenger } from "@/lib/featurebase";
import { getLocalizedPathname, resolveLocale } from "@/lib/i18n";

type HomeContentProps = {
	yieldSimulatorData?: YieldSimulatorLiveData;
	newsPosts?: NewsPost[];
};

export default function HomeContent({
	yieldSimulatorData,
	newsPosts,
}: HomeContentProps) {
	const t = useTranslations();
	const locale = resolveLocale(useLocale());
	const newsPath = getLocalizedPathname("news", locale);

	return (
		<>
			{/* Hero */}
			<HeroSection
				eyebrow={
					<HeroBadge
						icon={<ShieldCheck className="size-4" weight="fill" />}
						label={`${t("components_shared_trust_badges_audited_by")} Halborn & CREED`}
						href="https://github.com/ernorg/audits/"
						tone="emerald"
					/>
				}
				heading={
					<>
						{t("brand_hero_title_1")}
						<br />
						<Highlight>{t("brand_hero_title_2")}</Highlight>
						<br />
						{t("brand_hero_title_3")}
					</>
				}
				description={t("brand_hero_subtitle")}
				actions={
					<Button
						colorScheme="secondary"
						render={
							// biome-ignore lint/a11y/useAnchorContent: content provided by Button
							<a href="https://use.ern.app" />
						}
						size="lg"
						variant="solid"
					>
						{t("components_hero_launch_app")}
					</Button>
				}
				steps={[
					{
						title: t("components_how_it_works_step1_title"),
						description: t("components_how_it_works_step1_description"),
						icon: (
							<span className="flex -space-x-2">
								<TokenUSDC
									size={36}
									variant="background"
									className="rounded-full"
								/>
								<TokenUSDT
									size={36}
									variant="background"
									className="rounded-full"
								/>
							</span>
						),
					},
					{
						title: t("components_how_it_works_step2_title"),
						description: t("components_how_it_works_step2_description"),
						icon: (
							<TokenBTC
								size={36}
								variant="background"
								className="rounded-full"
							/>
						),
					},
					{
						title: t("components_how_it_works_step3_title"),
						description: t("components_how_it_works_step3_description"),
						icon: (
							<span className="flex -space-x-2">
								<TokenUSDC
									size={36}
									variant="background"
									className="rounded-full"
								/>
								<TokenUSDT
									size={36}
									variant="background"
									className="rounded-full"
								/>
								<TokenBTC
									size={36}
									variant="background"
									className="rounded-full"
								/>
							</span>
						),
					},
				]}
			/>

			{/* Yield Simulator */}
			<YieldSimulatorSection
				eyebrow={t("components_analytics_benchmark")}
				heading={t("components_yield_simulator_title")}
				description={t("components_yield_simulator_description")}
				liveData={yieldSimulatorData}
				labels={{
					initialDeposit: t("components_yield_simulator_deposit_label"),
					timeHorizon: t("components_yield_simulator_period_label"),
					view: t("components_yield_simulator_view"),
					chart: t("components_analytics_chart_view"),
					table: t("components_analytics_table_view"),
					yourPortfolio: t("components_yield_simulator_your_portfolio"),
					btcAccumulated: t("components_simulator_earned_btc"),
					btcValue: t("components_yield_simulator_btc_value"),
					btcExit: t("components_yield_simulator_btc_exit"),
					yearHeader: t("components_simulator_entry"),
					banksHeader: t("components_simulator_benchmark_banks"),
					treasuriesHeader: t("components_simulator_benchmark_treasuries"),
					aaveHeader: t("components_simulator_benchmark_aave"),
					ernHeader: t("brand_name"),
					sliderMin: t("components_yield_simulator_slider_min"),
					sliderMax: t("components_yield_simulator_slider_max"),
					vsLabel: t("components_yield_simulator_vs_label"),
					earnedBtcLabel: t("components_yield_simulator_earned_btc"),
					finalBalancesLabel: t("components_yield_simulator_final_balances"),
					methodologyNote: t("components_yield_simulator_methodology_note"),
				}}
			/>

			{/* Trust & Security */}
			<TrustProofSection
				variant="default"
				headingSize="2xl"
				eyebrow={t("components_shared_trust_features_label")}
				heading={t("components_trust_heading")}
				description={t("components_trust_description")}
				items={[
					{
						accent: "primary",
						ctaLabel: t("components_trust_audited_cta"),
						description: t("components_trust_audited_description"),
						eyebrow: t("components_trust_audited_eyebrow"),
						href: "https://github.com/ernorg/audits/",
						icon: <ShieldCheck weight="duotone" />,
						title: t("components_trust_audited_title"),
					},
					{
						accent: "emerald",
						ctaLabel: t("components_trust_bug_bounty_cta"),
						description: t("components_trust_bug_bounty_description"),
						eyebrow: t("components_shared_trust_features_bug_bounty_title"),
						href: "https://immunefi.com/bug-bounty/ern/information/",
						icon: <Bug weight="duotone" />,
						title: t("components_trust_bug_bounty_title"),
					},
					{
						accent: "blue",
						ctaLabel: t("components_trust_withdraw_cta"),
						description: t("components_trust_withdraw_description"),
						eyebrow: t(
							"components_shared_trust_features_withdraw_anytime_title",
						),
						href: "https://docs.ern.app",
						icon: <Timer weight="duotone" />,
						title: t("components_trust_withdraw_title"),
					},
				]}
			/>

			{/* FAQ */}
			<FaqSection
				headingSize="lg"
				eyebrow={t("components_faq_support")}
				heading={t("components_faq_heading")}
				description={t("components_faq_description")}
				// Featurebase FAQ contact CTA temporarily disabled.
				// contactLink={{
				// 	label: t("components_faq_feedback_contact"),
				// 	onClick: openMessenger,
				// }}
				items={[
					{
						question: t("components_faq_items_1_question"),
						answer: t("components_faq_items_1_answer"),
					},
					{
						question: t("components_faq_items_2_question"),
						answer: t("components_faq_items_2_answer"),
					},
					{
						question: t("components_faq_items_3_question"),
						answer: t("components_faq_items_3_answer"),
					},
					{
						question: t("components_faq_items_4_question"),
						answer: t("components_faq_items_4_answer"),
					},
					{
						question: t("components_faq_items_5_question"),
						answer: t("components_faq_items_5_answer"),
					},
					{
						question: t("components_faq_items_6_question"),
						answer: t("components_faq_items_6_answer"),
					},
					{
						question: t("components_faq_items_7_question"),
						answer: t("components_faq_items_7_answer"),
					},
				]}
			/>

			{/* Latest News */}
			{newsPosts && newsPosts.length > 0 && (
				<NewsFeedSection
					heading={t("components_news_feed_heading")}
					headingSize="2xl"
					cta={{
						label: t("components_news_feed_view_all"),
						href: newsPath,
					}}
					posts={newsPosts}
				/>
			)}
		</>
	);
}
