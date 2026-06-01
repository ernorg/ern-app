import { LockKey, ShieldCheck, Timer } from "@phosphor-icons/react";
import type { Meta, StoryObj } from "@storybook/react-vite";
import { CtaSection } from "@ui/components/marketing/cta-section";
import { Footer } from "@ui/components/marketing/footer";
import { Heading } from "@ui/components/marketing/heading";
import { Navbar } from "@ui/components/marketing/navbar";
import { PageHeroSection } from "@ui/components/marketing/page-hero-section";
import { TeamSection } from "@ui/components/marketing/team-section";
import { Text } from "@ui/components/marketing/text";
import { TrustProofSection } from "@ui/components/marketing/trust-proof-section";
import {
	getStorybookNavbarArgs,
	homepageCtaArgs,
	homepageFooterArgs,
} from "./homepage-content";

function Photo({ src, name }: { src: string; name: string }) {
	return (
		<img
			alt={name}
			className="absolute inset-0 h-full w-full object-cover"
			src={src}
		/>
	);
}

const teamMembers = [
	{
		id: "1",
		name: "Nuno Correia",
		role: "Growth",
		photo: <Photo src="/team/nuno-correia.jpg" name="Nuno Correia" />,
	},
	{
		id: "2",
		name: "Filipe Castro",
		role: "Operations",
		photo: <Photo src="/team/filipe-castro.jpg" name="Filipe Castro" />,
	},
	{
		id: "3",
		name: "Tiago Martins",
		role: "Engineering",
		photo: <Photo src="/team/tiago-martins.jpg" name="Tiago Martins" />,
	},
	{
		id: "4",
		name: "João Leite",
		role: "Growth",
		photo: <Photo src="/team/joao-leite.jpg" name="João Leite" />,
	},
	{
		id: "5",
		name: "Roberto Machado",
		role: "Engineering",
		photo: <Photo src="/team/roberto-machado.jpg" name="Roberto Machado" />,
	},
	{
		id: "6",
		name: "Miguel Palhas",
		role: "Engineering",
		photo: <Photo src="/team/miguel-palhas.jpg" name="Miguel Palhas" />,
	},
	{
		id: "7",
		name: "Luis Pinto",
		role: "Growth",
		photo: <Photo src="/team/luis-pinto.png" name="Luis Pinto" />,
	},
];

function AboutPage() {
	return (
		<div className="min-h-screen bg-background">
			{/* Navbar */}
			<Navbar {...getStorybookNavbarArgs("/about")} />

			{/* Hero — heading + image + philosophy in one unified section */}
			<PageHeroSection
				eyebrow="Our Mission"
				heading={
					<>
						Building the financial
						<br />
						infrastructure for the
						<br />
						Bitcoin standard.
					</>
				}
				image={
					<img
						src="/images/forest.jpg"
						alt="Douro river valley"
						className="h-[280px] w-full object-cover object-center sm:h-[340px] md:h-[480px]"
					/>
				}
			>
				{/* Split content — inside the hero section, same background */}
				<div className="grid grid-cols-1 gap-10 md:grid-cols-2 md:gap-16 lg:gap-24">
					<div className="flex flex-col gap-5">
						<div className="h-0.5 w-20 bg-primary" />
						<Heading as="h2" size="xl">
							We believe that Bitcoin is the ultimate reserve asset.
						</Heading>
					</div>
					<div className="flex flex-col gap-6">
						<Text size="lg">
							However, the current ecosystem forces holders into a difficult
							choice: leave capital idle to maintain self-custody, or take on
							unacceptable counterparty risk to generate yield.
						</Text>
						<Text size="lg">
							Ern was built to solve this. By utilizing stablecoins as the
							productive asset class — deploying them into delta-neutral
							strategies across DeFi — we can generate consistent, low-risk
							yield and automatically convert it into Bitcoin.
						</Text>
					</div>
				</div>
			</PageHeroSection>

			{/* Team */}
			<TeamSection heading="Core Contributors" members={teamMembers} />

			{/* Differentiator — 3-column card grid */}
			<TrustProofSection
				eyebrow="Differentiator"
				heading="How Ern Is Different"
				items={[
					{
						accent: "primary",
						ctaLabel: "Learn more",
						description:
							"Most yield protocols pay you in the same asset, usually inflationary dollars and/or tokens. Instead, Ern pays you daily yield in Bitcoin.",
						eyebrow: "Yield",
						href: "https://docs.ern.app",
						icon: <ShieldCheck weight="duotone" />,
						title: "Paid in Bitcoin, Every Day",
					},
					{
						accent: "emerald",
						ctaLabel: "View contracts",
						description:
							"Ern doesn't hold or control your funds. There's no leverage, looping, or recursive borrowing.",
						eyebrow: "Security",
						href: "https://github.com/ern-app/ern",
						icon: <LockKey weight="duotone" />,
						title: "Non-Custodial by Design",
					},
					{
						accent: "blue",
						ctaLabel: "View audits",
						description:
							"Your deposits and returns are safeguarded by open-source smart contracts reinforced with rigorous external security audits.",
						eyebrow: "Audited",
						href: "https://github.com/ernorg/audits/",
						icon: <Timer weight="duotone" />,
						title: "Audited & Open Source",
					},
				]}
			/>

			{/* CTA */}
			<CtaSection {...homepageCtaArgs} />

			{/* Footer */}
			<Footer {...homepageFooterArgs} />
		</div>
	);
}

const meta = {
	title: "Marketing/About",
	component: AboutPage,
	parameters: {
		layout: "fullscreen",
	},
} satisfies Meta<typeof AboutPage>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Default: Story = {};
