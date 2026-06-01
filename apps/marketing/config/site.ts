import { env } from "@/env";

const productionSiteUrl = "https://ern.app";

const resolveSiteUrl = () => {
	if (env.VERCEL_ENV === "production") {
		return productionSiteUrl;
	}

	if (env.VERCEL_URL) {
		return env.VERCEL_URL;
	}

	return env.NEXT_PUBLIC_SITE_URL;
};

export const siteConfig = {
	name: "Ern",
	url: resolveSiteUrl(),
	appUrl: "https://use.ern.app",
};
