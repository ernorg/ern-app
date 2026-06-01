"use client";

import { GithubLogo, TelegramLogo, XLogo } from "@phosphor-icons/react";
import { Footer as FooterDS } from "@ui/components/marketing/footer";
import { Logo } from "@ui/components/ui/logo";
import Link from "next/link";
import { useLocale, useTranslations } from "next-intl";
// Featurebase contact CTA temporarily disabled.
// import { openMessenger } from "@/lib/featurebase";
import { getLocalizedPathname, resolveLocale } from "@/lib/i18n";

export default function Footer() {
	const locale = resolveLocale(useLocale());
	const t = useTranslations();
	const aboutPath = getLocalizedPathname("about", locale);
	const shareAndEarnPath = getLocalizedPathname("shareAndEarn", locale);
	const newsPath = getLocalizedPathname("news", locale);
	const termsPath = getLocalizedPathname("terms", locale);
	const privacyPolicyPath = getLocalizedPathname("privacyPolicy", locale);

	return (
		<FooterDS
			logo={<Logo size="default" />}
			description={t("brand_description")}
			linkComponent={Link}
			columns={[
				{
					title: t("components_footer_menu"),
					links: [
						{ label: t("components_footer_about"), href: aboutPath },
						{
							label: t("components_footer_share_to_earn"),
							href: shareAndEarnPath,
						},
						{ label: t("navigation_news"), href: newsPath },
					],
				},
				{
					title: t("components_footer_resources"),
					links: [
						{
							label: t("components_footer_documentation"),
							href: "https://docs.ern.app",
							isExternal: true,
						},
						{
							label: t("components_footer_audit"),
							href: "https://github.com/ernorg/audits/",
							isExternal: true,
						},
						{
							label: t("components_footer_github"),
							href: "https://github.com/ern-app/ern",
							isExternal: true,
						},
						{
							label: t("components_footer_mcp"),
							href: "https://use.ern.app/api/public/v1/docs",
							isExternal: true,
						},
					],
				},
			]}
			socialLinks={[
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
			]}
			copyrightText={t("components_footer_copyright", {
				year: "{year}",
			})}
			legalLinksLabel={t("components_footer_legal")}
			legalLinks={[
				{ label: t("components_footer_terms"), href: termsPath },
				{
					label: t("components_footer_privacy"),
					href: privacyPolicyPath,
				},
				// Featurebase contact CTA temporarily disabled.
				// {
				// 	label: t("components_footer_contact"),
				// 	href: "#",
				// 	onClick: (event) => {
				// 		event.preventDefault();
				// 		openMessenger();
				// 	},
				// },
			]}
		/>
	);
}
