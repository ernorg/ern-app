import {
	ArrowsLeftRight,
	ArrowUpRight,
	Bug,
	ChartLineUp,
	CurrencyDollar,
	GithubLogo,
	Globe,
	List,
	ShareNetwork,
	ShieldCheck,
	TelegramLogo,
	Timer,
	X,
	XLogo,
} from "@phosphor-icons/react";
import { AnimatedValue } from "@ui/components/marketing/animated-value";
import type { AppShowcaseSectionProps } from "@ui/components/marketing/app-showcase-section";
import { AppShowcaseSection } from "@ui/components/marketing/app-showcase-section";
import type { CtaSectionProps } from "@ui/components/marketing/cta-section";
import { CtaSection } from "@ui/components/marketing/cta-section";
import type { FaqSectionProps } from "@ui/components/marketing/faq-section";
import { FaqSection } from "@ui/components/marketing/faq-section";
import type { FooterProps } from "@ui/components/marketing/footer";
import { Footer } from "@ui/components/marketing/footer";
import { HeroBadge } from "@ui/components/marketing/hero-badge";
import type { HeroSectionProps } from "@ui/components/marketing/hero-section";
import { HeroSection } from "@ui/components/marketing/hero-section";
import { Highlight } from "@ui/components/marketing/highlight";
import type { NavbarProps } from "@ui/components/marketing/navbar";
import { Navbar } from "@ui/components/marketing/navbar";
import type { NewsFeedSectionProps } from "@ui/components/marketing/news-feed-section";
import { NewsFeedSection } from "@ui/components/marketing/news-feed-section";
import type { TrustProofSectionProps } from "@ui/components/marketing/trust-proof-section";
import { TrustProofSection } from "@ui/components/marketing/trust-proof-section";
import { YieldSimulatorSection } from "@ui/components/marketing/yield-simulator-section";
import { Button } from "@ui/components/ui/button";
import {
	DropdownMenu,
	DropdownMenuContent,
	DropdownMenuRadioGroup,
	DropdownMenuRadioItem,
	DropdownMenuTrigger,
} from "@ui/components/ui/dropdown-menu";
import { Logo } from "@ui/components/ui/logo";
import { ThemeToggle } from "@ui/components/ui/theme-toggle";
import { TokenBTC, TokenUSDC, TokenUSDT } from "@web3icons/react";
import type { ReactNode } from "react";
import { useEffect, useState } from "react";

interface StorybookMarketingLinkProps {
	href: string;
	children: ReactNode;
	className?: string;
	target?: string;
	rel?: string;
	onClick?: (e: React.MouseEvent<HTMLAnchorElement>) => void;
}

const storybookMarketingStoryHrefs = {
	"/": "/?path=/story/marketing-homepage-page--default",
	"/about": "/?path=/story/marketing-about--default",
	"/share-and-earn": "/?path=/story/marketing-share-earn-page--default",
	"/news": "/?path=/story/marketing-news-index--default",
} as const;

function StorybookMarketingLink({
	href,
	children,
	className,
	target,
	rel,
	onClick,
}: StorybookMarketingLinkProps) {
	const storyHref =
		storybookMarketingStoryHrefs[
			href as keyof typeof storybookMarketingStoryHrefs
		];
	const resolvedHref = storyHref ?? href;

	return (
		<a
			className={className}
			href={resolvedHref}
			onClick={(e) => {
				onClick?.(e);
				if (e.defaultPrevented || !storyHref) {
					return;
				}
				e.preventDefault();
				window.top?.location.assign(resolvedHref);
			}}
			rel={storyHref ? undefined : rel}
			target={storyHref ? "_top" : target}
		>
			{children}
		</a>
	);
}

function StorybookThemeToggle() {
	const [isDark, setIsDark] = useState(false);

	useEffect(() => {
		document.documentElement.classList.toggle("dark", isDark);
		return () => document.documentElement.classList.remove("dark");
	}, [isDark]);

	return <ThemeToggle isDark={isDark} onToggle={() => setIsDark(!isDark)} />;
}

function LocaleSelector() {
	const [currentLocale, setCurrentLocale] = useState("en");

	return (
		<DropdownMenu>
			<DropdownMenuTrigger
				aria-label="Change language"
				className="ph-icon text-muted-foreground transition-colors hover:text-foreground"
			>
				<Globe className="size-5" />
			</DropdownMenuTrigger>
			<DropdownMenuContent align="end" className="min-w-36">
				<DropdownMenuRadioGroup
					value={currentLocale}
					onValueChange={(value) => setCurrentLocale(value)}
				>
					<DropdownMenuRadioItem value="en">
						<span className="w-6 font-mono text-xs uppercase text-muted-foreground">
							en
						</span>
						English
					</DropdownMenuRadioItem>
					<DropdownMenuRadioItem value="pt">
						<span className="w-6 font-mono text-xs uppercase text-muted-foreground">
							pt
						</span>
						Português
					</DropdownMenuRadioItem>
				</DropdownMenuRadioGroup>
			</DropdownMenuContent>
		</DropdownMenu>
	);
}

const appScreenshot = (
	<img
		alt="Ern app dashboard showing deposits, earnings, and yield performance"
		className="w-full"
		src="/app-screenshot.png"
	/>
);

const homepageNavbarArgs: NavbarProps = {
	logo: <Logo size="default" />,
	linkComponent: StorybookMarketingLink,
	navItems: [
		{ label: "Home", href: "/", isActive: true },
		{ label: "About Ern", href: "/about" },
		{ label: "Share & Earn", href: "/share-and-earn" },
		{ label: "News", href: "/news" },
		{
			label: "Documentation",
			href: "https://docs.ern.app",
			isExternal: true,
		},
	],
	ctaButton: {
		label: "Launch App",
		href: "https://use.ern.app",
		isExternal: true,
	},
	themeToggle: <StorybookThemeToggle />,
	localeSelector: <LocaleSelector />,
	externalLinkIcon: (
		<span className="ph-icon">
			<ArrowUpRight className="size-3.5" />
		</span>
	),
	menuIcon: (
		<span className="ph-icon">
			<List className="size-5" />
		</span>
	),
	closeIcon: (
		<span className="ph-icon">
			<X className="size-5" />
		</span>
	),
	pathname: "/",
	onHomeClick: () => undefined,
};

function getStorybookNavbarArgs(pathname: string): NavbarProps {
	return {
		...homepageNavbarArgs,
		pathname,
		navItems: homepageNavbarArgs.navItems?.map((item) => ({
			...item,
			isActive: item.href === pathname,
		})),
	};
}

const homepageHeroArgs: HeroSectionProps = {
	eyebrow: (
		<HeroBadge
			icon={<ShieldCheck className="size-4" weight="fill" />}
			label="Audited by Halborn & CREED"
			href="https://github.com/ernorg/audits/"
			tone="emerald"
		/>
	),
	heading: (
		<>
			Your Stablecoins
			<br />
			<Highlight>Earning Bitcoin</Highlight>
			<br />
			Every Day
		</>
	),
	description: "Deposit stablecoins. Earn Bitcoin. Withdraw anytime.",
	actions: (
		<Button
			colorScheme="secondary"
			render={
				// biome-ignore lint/a11y/useAnchorContent: content provided by Button
				<a href="https://use.ern.app" />
			}
			size="lg"
			variant="solid"
		>
			Launch App
		</Button>
	),
	stats: [
		{
			label: "Current APY",
			sublabel: "Updated hourly",
			value: <AnimatedValue decimals={2} suffix="%" value={5.22} />,
		},
		{
			label: "Highest Daily APY",
			sublabel: "Over the last 12 months",
			value: <AnimatedValue decimals={2} suffix="%" value={16.34} />,
		},
		{
			label: "Deposit",
			value: "USDC & USDT",
		},
		{
			label: "Daily Payout",
			value: "Bitcoin",
			highlight: true,
		},
	],
	steps: [
		{
			title: "Deposit Stablecoins",
			description:
				"USDC or USDT into audited smart contracts. Your principal stays protected at all times.",
			icon: (
				<span className="flex -space-x-2">
					<TokenUSDC size={36} variant="background" className="rounded-full" />
					<TokenUSDT size={36} variant="background" className="rounded-full" />
				</span>
			),
		},
		{
			title: "Earn Bitcoin",
			description:
				"Daily yield paid in Bitcoin, automatically converted from battle-tested DeFi lending returns.",
			icon: (
				<TokenBTC size={36} variant="background" className="rounded-full" />
			),
		},
		{
			title: "Withdraw Anytime",
			description:
				"Your full deposit and earned Bitcoin. No lockups, no queues, no penalties.",
			icon: (
				<span className="flex -space-x-2">
					<TokenUSDC size={36} variant="background" className="rounded-full" />
					<TokenUSDT size={36} variant="background" className="rounded-full" />
					<TokenBTC size={36} variant="background" className="rounded-full" />
				</span>
			),
		},
	],
};

const homepageAppShowcaseArgs: AppShowcaseSectionProps = {
	features: [
		{
			id: "yield",
			icon: <ChartLineUp weight="regular" />,
			tabLabel: "Yield Dashboard",
			heading: "Your yield dashboard, simplified.",
			description:
				"Track deposits, monitor daily Bitcoin earnings, and withdraw anytime — all from a single interface.",
			cta: {
				label: "Launch App",
				href: "https://use.ern.app",
			},
			screenshot: appScreenshot,
			backgroundImage: "/hero-background.png",
		},
		{
			id: "onramp",
			icon: <CurrencyDollar weight="regular" />,
			tabLabel: "Onramp",
			heading: "Buy stablecoins directly.",
			description:
				"Convert fiat to USDC or USDT without leaving the app. Fund your position in minutes with cards or bank transfers.",
			cta: {
				label: "Launch App",
				href: "https://use.ern.app",
			},
			screenshot: appScreenshot,
			backgroundImage: "/hero-background.png",
		},
		{
			id: "bridge",
			icon: <ArrowsLeftRight weight="regular" />,
			tabLabel: "BTC Bridge",
			heading: "Bridge wBTC to native Bitcoin.",
			description:
				"Convert your wrapped Bitcoin earnings to native BTC on the Bitcoin network. Self-custody your yield.",
			cta: {
				label: "Launch App",
				href: "https://use.ern.app",
			},
			screenshot: appScreenshot,
			backgroundImage: "/hero-background.png",
		},
		{
			id: "share-earn",
			icon: <ShareNetwork weight="regular" />,
			tabLabel: "Share & Earn",
			heading: "Earn from every referral.",
			description:
				"Invite friends to Ern and earn a share of their yield — paid in Bitcoin, every day. No caps, no limits.",
			cta: {
				label: "Learn More",
				href: "/share-and-earn",
			},
			screenshot: appScreenshot,
			backgroundImage: "/hero-background.png",
		},
	],
};

const homepageTrustProofArgs: TrustProofSectionProps = {
	variant: "default",
	headingSize: "2xl",
	eyebrow: "Trust & Security",
	heading: "Verifiable. Not promised.",
	description:
		"Every claim on this page is backed by on-chain data, public audit reports, or open-source code.",
	items: [
		{
			accent: "primary",
			ctaLabel: "View audit reports",
			description:
				"Audited by Halborn and CREED. Full reports publicly available. All critical and medium findings resolved before mainnet deployment.",
			eyebrow: "Audited",
			href: "https://github.com/ernorg/audits/",
			icon: <ShieldCheck weight="duotone" />,
			title: "Audits by Halborn & CREED",
		},
		{
			accent: "emerald",
			ctaLabel: "View bug bounty",
			description:
				"Active bug bounty program on Immunefi with paid rewards for vulnerability reports. White-hat researchers continuously stress-test the protocol.",
			eyebrow: "Bug Bounty",
			href: "https://immunefi.com/bug-bounty/ern/information/",
			icon: <Bug weight="duotone" />,
			title: "Bug Bounty on Immunefi",
		},
		{
			accent: "blue",
			ctaLabel: "Read documentation",
			description:
				"Withdraw your principal and earned Bitcoin at any time. No exit windows, no waiting periods, no penalties.",
			eyebrow: "Withdraw Anytime",
			href: "https://docs.ern.app",
			icon: <Timer weight="duotone" />,
			title: "No Lockups. No Queues.",
		},
	],
};

const homepageNewsFeedArgs: NewsFeedSectionProps = {
	heading: "Latest from the blog",
	headingSize: "2xl",
	posts: [
		{
			title: "Ern Protocol Audit Report by Halborn",
			excerpt:
				"A comprehensive security audit covering all smart contract modules, access controls, and economic attack vectors.",
			href: "/news/halborn-audit",
			category: "Security",
			categoryTone: "emerald",
			ctaLabel: "Read report",
		},
		{
			title: "How Ern Converts Stablecoin Yield into Bitcoin",
			excerpt:
				"A technical deep-dive into the yield generation and BTC conversion pipeline that powers daily payouts.",
			href: "/news/yield-to-btc",
			category: "Education",
			categoryTone: "blue",
		},
		{
			title: "Introducing Share & Earn: Referral Rewards in Bitcoin",
			excerpt:
				"Invite friends to Ern and earn a share of their yield — paid in Bitcoin, every day.",
			href: "/news/share-and-earn",
			category: "Product",
			categoryTone: "primary",
		},
		{
			title: "CREED Security Assessment: Full Report Published",
			excerpt:
				"An independent code maturity and security assessment validating the protocol's architecture and risk management.",
			href: "/news/creed-audit",
			category: "Security",
			categoryTone: "emerald",
			ctaLabel: "Read report",
		},
		{
			title: "Understanding DeFi Yield: Where Do Returns Come From?",
			excerpt:
				"A plain-language explainer of how decentralized money markets generate yield from over-collateralized lending.",
			href: "/news/defi-yield-explained",
			category: "Education",
			categoryTone: "blue",
		},
	],
};

const homepageFaqArgs: FaqSectionProps = {
	headingSize: "lg",
	eyebrow: "Support",
	heading: "Frequently asked questions",
	description:
		"Can't find what you're looking for? Reach out to our team — we reply personally.",
	contactLink: {
		label: "Get in touch",
		href: "#",
	},
	items: [
		{
			question: "Where do the returns come from?",
			answer:
				"Returns are generated through battle-tested Decentralized Money Markets (DMMs) on the Ethereum mainnet, chosen for their long track record, deep liquidity, and proven security. You earn the prevailing market supply rate paid by borrowers. This is real yield derived from over-collateralized loans, not inflationary token emissions.",
		},
		{
			question: "How is Ern different from other yield protocols?",
			answer:
				"Most yield protocols pay you in the same asset, usually inflationary dollars and/or tokens. Instead, Ern pays you daily yield in Bitcoin.",
		},
		{
			question: "Are my deposits and returns safe?",
			answer:
				"Ern doesn't hold or control your funds. You control your wallet and private keys. There's no leverage, looping, or recursive borrowing. Your deposits and returns are safeguarded by open-source smart contracts reinforced with rigorous external security audits.",
		},
		{
			question: "Is there a lockup period?",
			answer:
				"No. You can withdraw your principal and your earnings at any time. There are no unbonding periods or withdrawal queues.",
		},
		{
			question: "Does Ern run on the Ethereum mainnet?",
			answer:
				"Yes, Ern operates on Ethereum mainnet, leveraging the security and liquidity of the largest DeFi ecosystem.",
		},
		{
			question: "How do I track my position?",
			answer:
				"Get real-time on-chain data on your deposits, withdrawals, earnings, and overall performance by connecting your wallet.",
		},
		{
			question: "Is there an Ern token?",
			answer:
				"No. Ern does not have a token. Be wary of any airdrops or claims.",
		},
	],
};

const homepageCtaArgs: CtaSectionProps = {
	eyebrow: "Start Now",
	heading: "Deposit stablecoins today. Start earning bitcoin tomorrow.",
	actions: (
		<>
			<Button
				colorScheme="secondary"
				render={
					// biome-ignore lint/a11y/useAnchorContent: content provided by Button
					<a href="https://use.ern.app" />
				}
				size="lg"
				variant="solid"
			>
				Launch App
			</Button>
			<Button colorScheme="secondary" size="lg" variant="soft">
				Talk to us
			</Button>
		</>
	),
};

const homepageFooterArgs: FooterProps = {
	linkComponent: StorybookMarketingLink,
	logo: <Logo size="default" />,
	description:
		"A non-custodial protocol designed to turn stablecoin yield into long-term Bitcoin accumulation. Stable capital. Bitcoin accumulation. A hedge for the future.",
	columns: [
		{
			title: "Menu",
			links: [
				{ label: "About Ern", href: "/about" },
				{ label: "Share & Earn", href: "/share-and-earn" },
				{ label: "News", href: "/news" },
			],
		},
		{
			title: "Resources",
			links: [
				{
					label: "Documentation",
					href: "https://docs.ern.app",
					isExternal: true,
				},
				{
					label: "Audit",
					href: "https://github.com/ernorg/audits/",
					isExternal: true,
				},
				{
					label: "Github",
					href: "https://github.com/ern-app/ern",
					isExternal: true,
				},
			],
		},
	],
	socialLinks: [
		{
			icon: <TelegramLogo weight="fill" />,
			href: "https://t.me/ernofficial",
			label: "Telegram",
		},
		{
			icon: <XLogo weight="fill" />,
			href: "https://x.com/ernapp",
			label: "X",
		},
		{
			icon: <GithubLogo weight="fill" />,
			href: "https://github.com/ernorg",
			label: "GitHub",
		},
	],
	copyrightText: "\u00a9 Ern {year}. All rights reserved.",
	legalLinks: [
		{ label: "Terms of Service", href: "/terms" },
		{ label: "Privacy Policy", href: "/privacy" },
		{ label: "Contact", href: "#" },
	],
};

function HomepageStoryPage() {
	return (
		<div className="min-h-screen bg-background">
			<Navbar {...homepageNavbarArgs} />
			<HeroSection {...homepageHeroArgs} />
			<YieldSimulatorSection />
			<AppShowcaseSection {...homepageAppShowcaseArgs} />
			<NewsFeedSection {...homepageNewsFeedArgs} />
			<TrustProofSection {...homepageTrustProofArgs} />
			<FaqSection {...homepageFaqArgs} />
			<CtaSection {...homepageCtaArgs} />
			<Footer {...homepageFooterArgs} />
		</div>
	);
}

export {
	HomepageStoryPage,
	homepageAppShowcaseArgs,
	homepageCtaArgs,
	homepageFaqArgs,
	homepageFooterArgs,
	homepageHeroArgs,
	homepageNavbarArgs,
	homepageNewsFeedArgs,
	homepageTrustProofArgs,
	getStorybookNavbarArgs,
	StorybookMarketingLink,
};
