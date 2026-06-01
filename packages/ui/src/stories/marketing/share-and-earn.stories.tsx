import { HandCoins, ShareNetwork } from "@phosphor-icons/react";
import type { Meta, StoryObj } from "@storybook/react-vite";
import { CtaSection } from "@ui/components/marketing/cta-section";
import { Footer } from "@ui/components/marketing/footer";
import { Navbar } from "@ui/components/marketing/navbar";
import { ReferralSimulatorFocusSection } from "@ui/components/marketing/referral-simulator-focus-section";
import { ReferralCalculatorCard } from "@ui/components/marketing/referral-simulator-section";
import { ShareAndEarnHeroSection } from "@ui/components/marketing/share-and-earn-hero-section";
import { Button } from "@ui/components/ui/button";
import { TokenBTC } from "@web3icons/react";
import {
	getStorybookNavbarArgs,
	homepageCtaArgs,
	homepageFooterArgs,
} from "./homepage-content";

/* ------------------------------------------------------------------ */
/*  Page                                                               */
/* ------------------------------------------------------------------ */

function ShareAndEarnPage() {
	return (
		<div className="min-h-screen bg-background">
			<Navbar {...getStorybookNavbarArgs("/share-and-earn")} />

			<ShareAndEarnHeroSection
				eyebrow="Referral Program"
				headingPrefix="Share &"
				headingHighlight="Earn"
				subtext="When people you invite earn, you earn too. Receive a 10% Bitcoin reward proportional to their earnings, paid daily and uncapped."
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
						Start Earning
					</Button>
				}
				card={<ReferralCalculatorCard />}
				steps={[
					{
						title: "Share your link",
						description:
							"Generate your referral link in the app. Share it with anyone.",
						icon: (
							<ShareNetwork weight="duotone" className="size-7 text-primary" />
						),
					},
					{
						title: "They deposit & earn",
						description:
							"When your referrals earn yield, you receive 10% of their earnings.",
						accent: true,
						icon: (
							<TokenBTC
								size={28}
								variant="background"
								className="rounded-full"
							/>
						),
					},
					{
						title: "Collect every week",
						description:
							"Rewards paid in Bitcoin from the protocol treasury. No cap.",
						icon: (
							<HandCoins weight="duotone" className="size-7 text-primary" />
						),
					},
				]}
			/>

			{/* Option B — "Focus" layout with inline editable text */}
			<ReferralSimulatorFocusSection />

			<CtaSection {...homepageCtaArgs} />
			<Footer {...homepageFooterArgs} />
		</div>
	);
}

/* ------------------------------------------------------------------ */
/*  Story config                                                       */
/* ------------------------------------------------------------------ */

const meta = {
	title: "Marketing/Share & Earn/Page",
	component: ShareAndEarnPage,
	parameters: {
		layout: "fullscreen",
	},
} satisfies Meta<typeof ShareAndEarnPage>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {};
