"use client";

import { Bug, ShieldCheck, Timer } from "@phosphor-icons/react";
import { Heading } from "@ui/components/marketing/heading";
import { PageHeroSection } from "@ui/components/marketing/page-hero-section";
import { TeamSection } from "@ui/components/marketing/team-section";
import { Text } from "@ui/components/marketing/text";
import { TrustProofSection } from "@ui/components/marketing/trust-proof-section";
import Image from "next/image";
import { useTranslations } from "next-intl";
import { resolveMediaUrl } from "@/lib/cms/media";
import type { TeamMember } from "@/lib/cms/types";
import { isMedia } from "@/lib/cms/types";

interface AboutContentProps {
	teamMembers: TeamMember[];
}

export default function AboutContent({ teamMembers }: AboutContentProps) {
	const t = useTranslations();

	const members = teamMembers
		.map((member) => {
			const photo = isMedia(member.photo) ? member.photo : null;
			if (!photo?.url) return null;

			const photoUrl = resolveMediaUrl(photo.url);

			return {
				id: String(member.id),
				name: member.name,
				role: member.role,
				photo: (
					<Image
						src={photoUrl}
						alt={member.name}
						fill
						className="object-cover"
						sizes="(max-width: 640px) 50vw, (max-width: 1024px) 50vw, 33vw"
					/>
				),
			};
		})
		.filter((m): m is NonNullable<typeof m> => m !== null);

	return (
		<>
			{/* Hero + image + philosophy — one unified section */}
			<PageHeroSection
				eyebrow={t("pages_about_hero_eyebrow")}
				heading={t("pages_about_hero_headline")}
				image={
					<Image
						src="/images/forest.jpg"
						alt={t("pages_about_title")}
						width={1920}
						height={1080}
						className="h-[280px] w-full object-cover object-center sm:h-[340px] md:h-[480px]"
						priority
					/>
				}
			>
				<div className="grid grid-cols-1 gap-10 md:grid-cols-2 md:gap-16 lg:gap-24">
					<div className="flex flex-col gap-5">
						<div className="h-0.5 w-20 bg-primary" />
						<Heading as="h2" size="xl">
							{t("pages_about_philosophy_headline")}
						</Heading>
					</div>
					<div className="flex flex-col gap-6">
						<Text size="lg">{t("pages_about_philosophy_paragraph_1")}</Text>
						<Text size="lg">{t("pages_about_philosophy_paragraph_2")}</Text>
					</div>
				</div>
			</PageHeroSection>

			{/* Team */}
			<TeamSection heading={t("pages_about_team_headline")} members={members} />

			{/* Differentiator */}
			<TrustProofSection
				eyebrow={t("pages_about_how_it_works_label")}
				heading={t("pages_about_how_it_works_headline")}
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
		</>
	);
}
