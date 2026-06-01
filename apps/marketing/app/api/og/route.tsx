import { ImageResponse } from "next/og";
import type { NextRequest } from "next/server";
import { getTranslations } from "next-intl/server";
import { createLoader } from "nuqs/server";
import { OgBase } from "@/components/og/og-base";
import { loadFontShareFont, loadGoogleFont } from "@/lib/fonts";
import { openGraphSearchParams } from "@/lib/opengraph";

export const contentType = "image/png";
export const alt = "OpenGraph Image";
export const size = { width: 1200, height: 630 };

export const GET = async (req: NextRequest) => {
	const t = await getTranslations();
	const { title, description } = createLoader(openGraphSearchParams)(req);

	return new ImageResponse(
		<OgBase
			title={title ?? t("brand_name")}
			description={description ?? t("brand_description")}
			siteName={t("brand_name")}
			siteTagline={t("brand_tagline")}
		/>,
		{
			width: 1200,
			height: 630,
			fonts: [
				{
					name: "Inter",
					data: await loadGoogleFont("Inter", 400),
					weight: 400,
					style: "normal",
				},
				{
					name: "Inter",
					data: await loadGoogleFont("Inter", 600),
					weight: 600,
					style: "normal",
				},
				{
					name: "Clash Grotesk",
					data: await loadFontShareFont("Clash Grotesk", 500),
					weight: 500,
					style: "normal",
				},
			],
		},
	);
};
