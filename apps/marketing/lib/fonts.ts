import type { FontWeight } from "satori";

/**
 * Load Google Font for use in OG images with Satori
 */
export const loadGoogleFont = async (font: string, weight: FontWeight) => {
	const url = `https://fonts.googleapis.com/css2?family=${font}:wght@${weight}`;
	const css = await (await fetch(url)).text();
	const resource = css.match(
		/src: url\((.+)\) format\('(opentype|truetype)'\)/,
	);

	if (resource) {
		const response = await fetch(resource[1]);
		if (response.status === 200) {
			return await response.arrayBuffer();
		}
	}

	throw new Error("failed to load font data");
};

/**
 * Load FontShare font for use in OG images with Satori.
 * FontShare uses a different CSS format than Google Fonts.
 */
export const loadFontShareFont = async (font: string, weight: FontWeight) => {
	const slug = font.toLowerCase().replace(/\s+/g, "-");
	const url = `https://api.fontshare.com/v2/css?f[]=${slug}@${weight}&display=swap`;
	const css = await (await fetch(url)).text();

	// Satori requires truetype — match .ttf specifically (not woff2/woff)
	const resource = css.match(/url\('([^']+\.ttf)'\)\s*format\('truetype'\)/);

	if (resource) {
		const fontUrl = resource[1].startsWith("//")
			? `https:${resource[1]}`
			: resource[1];
		const response = await fetch(fontUrl);
		if (response.status === 200) {
			return await response.arrayBuffer();
		}
	}

	throw new Error(`failed to load FontShare font: ${font} ${weight}`);
};
