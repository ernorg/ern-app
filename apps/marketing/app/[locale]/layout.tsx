import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { hasLocale, NextIntlClientProvider } from "next-intl";
import {
	getMessages,
	getTranslations,
	setRequestLocale,
} from "next-intl/server";
import type { ReactNode } from "react";
import { Toaster } from "sonner";
import Footer from "@/components/layout/footer";
import MenuTop from "@/components/layout/menu-top";
import SiteCta from "@/components/layout/site-cta";
import { Analytics } from "@/components/shared/analytics";
import ScrollToTop from "@/components/shared/scroll-to-top";
import { metadataConfig } from "@/config/metadata";
import { siteConfig } from "@/config/site";
import { routing } from "@/i18n/routing";
import {
	getDirection,
	getLocaleAlternatesForHome,
	getLocalizedHomePath,
	getOpenGraphLocale,
	resolveLocale,
} from "@/lib/i18n";
import { Providers } from "@/providers/providers";
import "./globals.css";

type Props = {
	children: ReactNode;
	params: Promise<{ locale: string }>;
};

export const generateMetadata = async ({
	params,
}: Omit<Props, "children">): Promise<Metadata> => {
	const { locale: rawLocale } = await params;
	const locale = resolveLocale(rawLocale);
	const t = await getTranslations({ locale });
	const homePath = getLocalizedHomePath(locale);

	return {
		metadataBase: new URL(siteConfig.url),
		...metadataConfig,
		title: {
			template: `%s – ${siteConfig.name}`,
			default: `${t("brand_tagline")} – ${siteConfig.name}`,
		},
		description: t("brand_description"),
		alternates: {
			canonical: `${siteConfig.url}${homePath}`,
			languages: getLocaleAlternatesForHome(siteConfig.url),
		},
		openGraph: {
			...metadataConfig.openGraph,
			locale: getOpenGraphLocale(locale),
			url: `${siteConfig.url}${homePath}`,
		},
		icons: {
			icon: "/favicon.svg",
		},
	};
};

export default async function LocaleLayout({ children, params }: Props) {
	const { locale } = await params;
	if (!hasLocale(routing.locales, locale)) {
		notFound();
	}

	setRequestLocale(locale);

	const resolvedLocale = resolveLocale(locale);
	const messages = await getMessages({ locale: resolvedLocale });
	const direction = getDirection(resolvedLocale);

	return (
		<html
			dir={direction}
			lang={resolvedLocale}
			suppressHydrationWarning
			data-scroll-behavior="smooth"
		>
			<head>
				<link
					rel="stylesheet"
					href="https://api.fontshare.com/v2/css?f[]=clash-grotesk@200,300,400,500,600&display=swap"
				/>
			</head>
			<body className="font-sans">
				<NextIntlClientProvider locale={resolvedLocale} messages={messages}>
					<Providers>
						<ScrollToTop />
						<MenuTop />
						<section className="relative z-0" style={{ overflow: "hidden" }}>
							<div style={{ height: "100%", paddingTop: "0" }}>{children}</div>
						</section>
						<SiteCta />
						<Footer />
					</Providers>
				</NextIntlClientProvider>
				<Toaster />
				<Analytics />
			</body>
		</html>
	);
}
