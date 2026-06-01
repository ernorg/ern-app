/**
 * Ern Brand Constants
 * Single source of truth for brand colors, assets, and styling.
 */

export const brand = {
	colors: {
		primary: "#EC662C",
		primaryHex: "ec662c",
	},
	name: "Ern",
	/** Path to favicon SVG (relative to public folder) */
	faviconPath: "/favicon.svg",
} as const;

/**
 * SVG markup for the Ern icon (transparent background, orange icon)
 * Use this for inline SVG or data URIs
 */
export const iconSvg = `<svg width="32" height="32" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
  <mask id="ern-icon-mask" style="mask-type:alpha" maskUnits="userSpaceOnUse" x="0" y="0" width="24" height="24">
    <path d="M0 21.3588C0 9.56268 9.56268 0 21.3588 0H24V24H0V21.3588Z" fill="#D9D9D9"/>
  </mask>
  <g mask="url(#ern-icon-mask)">
    <path d="M23.9995 21.129H53.397V24H28.022L49.8999 36.6319L48.4644 39.1183L26.4858 26.4288L39.1899 48.4327L36.7036 49.8682L23.9995 27.8634V53.2843H21.1294V24H-8.26807V21.129H17.3071L-4.83936 8.34293L-3.40381 5.85659L18.6421 18.5851L5.92822 -3.43637L8.41455 -4.87192L21.1294 17.1505V-8.26547H23.9995V21.129Z" fill="#EC662C"/>
  </g>
</svg>`;

/**
 * Data URI for the Ern icon SVG
 * Use this when you need to embed the icon without a file reference
 */
export const iconDataUri = `data:image/svg+xml,${encodeURIComponent(iconSvg)}`;
