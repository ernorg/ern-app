import type { Metadata } from "next";
import { siteConfig } from "@/config/site";
import { getOpenGraphImageUrl } from "@/lib/opengraph";

export const metadataConfig: Metadata = {
	applicationName: siteConfig.name,
	keywords: [
		// Primary keywords
		"stablecoins earning bitcoin",
		"bitcoin yield daily",
		"earn bitcoin with stablecoins",
		"stablecoin bitcoin yield",

		// DeFi keywords
		"non-custodial bitcoin yield",
		"battle-tested money market",
		"aave yield protocol",
		"decentralized yield protocol",
		"ethereum defi yield",

		// Product keywords
		"USDC bitcoin yield",
		"USDT bitcoin yield",
		"stablecoin APY",
		"daily bitcoin payout",
		"crypto passive income",

		// Brand/category keywords
		"DeFi",
		"yield",
		"stablecoins",
		"Bitcoin",
		"USDC",
		"USDT",
		"Aave",
		"crypto yield",
		"stablecoin yield",
		"Bitcoin earnings",
		"web3 yield",
		"ethereum yield",
	],
	authors: [{ name: "Ern", url: siteConfig.url }],
	creator: "Ern",
	publisher: "Ern",
	category: "Finance",
	classification: "DeFi Yield Protocol",
	robots: {
		index: true,
		follow: true,
		googleBot: {
			index: true,
			follow: true,
			"max-video-preview": -1,
			"max-image-preview": "large",
			"max-snippet": -1,
		},
	},
	openGraph: {
		url: "/",
		siteName: siteConfig.name,
		locale: "en_US",
		type: "website",
		images: { url: getOpenGraphImageUrl({}), width: 1200, height: 630 },
	},
	twitter: {
		site: "@ern_app",
		creator: "@ern_app",
		card: "summary_large_image",
	},
	other: {
		"geo.region": "US",
		"geo.placename": "United States",
	},
};
