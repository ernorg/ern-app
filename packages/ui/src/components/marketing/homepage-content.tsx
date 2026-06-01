import {
	ArrowsLeftRight,
	ChartLineUp,
	CurrencyDollar,
	ShareNetwork,
	ShieldCheck,
} from "@phosphor-icons/react";
import { TokenBTC, TokenUSDC, TokenUSDT } from "@web3icons/react";
import { Button } from "../ui/button";
import { AnimatedValue } from "./animated-value";
import { AppShowcaseSection } from "./app-showcase-section";
import { type FAQItem, FaqSection } from "./faq-section";
import { HeroSection, type HeroStep } from "./hero-section";
import { Highlight } from "./highlight";
import type { NewsPost } from "./news-card";
import { NewsFeedSection } from "./news-feed-section";
import { type TrustProofItem, TrustProofSection } from "./trust-proof-section";
import { YieldSimulatorSection } from "./yield-simulator-section";

interface AnimatedStatValue {
	decimals?: number;
	suffix?: string;
	value: number;
}

interface HomepageHeroStat {
	label: string;
	sublabel?: string;
	value: string | AnimatedStatValue;
	highlight?: boolean;
}

interface HomepageHeroContent {
	auditHref: string;
	auditLabel: string;
	description: string;
	launchAppHref: string;
	launchAppLabel: string;
	stats: HomepageHeroStat[];
	stepIcons: Array<Array<"btc" | "usdc" | "usdt">>;
	steps: Array<Pick<HeroStep, "title" | "description">>;
	title: {
		line1: string;
		line2: string;
		line3: string;
	};
}

interface HomepageAppFeature {
	id: string;
	tabLabel: string;
	heading: string;
	description: string;
	cta: {
		label: string;
		href: string;
		isExternal?: boolean;
	};
	screenshot: {
		src: string;
		alt: string;
	};
}

interface HomepageAppShowcaseContent {
	features: HomepageAppFeature[];
}

interface HomepageTrustProofContent {
	description: string;
	eyebrow: string;
	heading: string;
	headingSize?: "lg" | "2xl";
	items: TrustProofItem[];
	variant?: "default" | "warm";
}

interface HomepageNewsContent {
	eyebrow: string;
	heading: string;
	headingSize?: "lg" | "2xl";
	posts: NewsPost[];
}

interface HomepageFaqContent {
	contactLink: {
		label: string;
		href?: string;
		onClick?: () => void;
	};
	description: string;
	eyebrow: string;
	heading: string;
	headingHighlight?: string;
	headingSize?: "lg" | "2xl";
	items: FAQItem[];
}

interface HomepageContentProps {
	appShowcase: HomepageAppShowcaseContent;
	faq: HomepageFaqContent;
	hero: HomepageHeroContent;
	news: HomepageNewsContent;
	trustProof: HomepageTrustProofContent;
}

const featureIcons = {
	bridge: <ArrowsLeftRight weight="regular" />,
	onramp: <CurrencyDollar weight="regular" />,
	"share-earn": <ShareNetwork weight="regular" />,
	yield: <ChartLineUp weight="regular" />,
} as const;

function renderTokenIcons(tokens: Array<"btc" | "usdc" | "usdt">) {
	const icons = {
		btc: <TokenBTC className="rounded-full" size={36} variant="background" />,
		usdc: <TokenUSDC className="rounded-full" size={36} variant="background" />,
		usdt: <TokenUSDT className="rounded-full" size={36} variant="background" />,
	} as const;

	return (
		<span className="flex -space-x-2">
			{tokens.map((token) => (
				<span key={token}>{icons[token]}</span>
			))}
		</span>
	);
}

function HomepageContent({
	appShowcase,
	faq,
	hero,
	news,
	trustProof,
}: HomepageContentProps) {
	return (
		<>
			<HeroSection
				eyebrow={
					<a
						className="flex items-center gap-2 text-muted-foreground transition-colors hover:text-foreground"
						href={hero.auditHref}
						rel="noopener noreferrer"
						target="_blank"
					>
						<ShieldCheck className="size-4" weight="fill" />
						<span className="text-sm">{hero.auditLabel}</span>
					</a>
				}
				heading={
					<>
						{hero.title.line1}
						<br />
						<Highlight>{hero.title.line2}</Highlight>
						<br />
						{hero.title.line3}
					</>
				}
				description={hero.description}
				actions={
					<Button
						colorScheme="secondary"
						render={
							// biome-ignore lint/a11y/useAnchorContent: content provided by Button
							<a href={hero.launchAppHref} />
						}
						size="lg"
						variant="solid"
					>
						{hero.launchAppLabel}
					</Button>
				}
				stats={hero.stats.map((stat) => ({
					...stat,
					value:
						typeof stat.value === "string" ? (
							stat.value
						) : (
							<AnimatedValue
								decimals={stat.value.decimals ?? 0}
								suffix={stat.value.suffix}
								value={stat.value.value}
							/>
						),
				}))}
				steps={hero.steps.map((step, index) => ({
					...step,
					icon: renderTokenIcons(hero.stepIcons[index] ?? []),
				}))}
			/>

			<AppShowcaseSection
				features={appShowcase.features.map((feature) => ({
					backgroundImage: "/hero-background.png",
					cta: feature.cta,
					description: feature.description,
					heading: feature.heading,
					icon: featureIcons[feature.id as keyof typeof featureIcons],
					id: feature.id,
					screenshot: (
						<img
							alt={feature.screenshot.alt}
							className="w-full"
							src={feature.screenshot.src}
						/>
					),
					tabLabel: feature.tabLabel,
				}))}
			/>

			<YieldSimulatorSection />

			<TrustProofSection
				description={trustProof.description}
				eyebrow={trustProof.eyebrow}
				heading={trustProof.heading}
				headingSize={trustProof.headingSize}
				items={trustProof.items}
				variant={trustProof.variant}
			/>

			<NewsFeedSection
				eyebrow={news.eyebrow}
				heading={news.heading}
				headingSize={news.headingSize}
				posts={news.posts}
			/>

			<FaqSection
				contactLink={faq.contactLink}
				description={faq.description}
				eyebrow={faq.eyebrow}
				heading={
					faq.headingHighlight ? (
						<>
							{faq.heading} <Highlight>{faq.headingHighlight}</Highlight>
						</>
					) : (
						faq.heading
					)
				}
				headingSize={faq.headingSize}
				items={faq.items}
			/>
		</>
	);
}

export {
	HomepageContent,
	type HomepageAppFeature,
	type HomepageAppShowcaseContent,
	type HomepageContentProps,
	type HomepageFaqContent,
	type HomepageHeroContent,
	type HomepageNewsContent,
	type HomepageTrustProofContent,
};
