import { withSentryConfig } from "@sentry/nextjs";
import type { NextConfig } from "next";
import createNextIntlPlugin from "next-intl/plugin";

const withNextIntl = createNextIntlPlugin("./i18n/request.ts");

const nextConfig: NextConfig = {
	reactStrictMode: false,

	async rewrites() {
		return [
			{
				source: "/og",
				destination: "/api/og",
			},
		];
	},

	images: {
		remotePatterns: [
			{
				protocol: "https",
				hostname: "cms.ern.app",
				pathname: "/api/media/**",
			},
		],
	},

	experimental: {
		optimizePackageImports: ["recharts", "framer-motion"],
	},
};

export default withSentryConfig(withNextIntl(nextConfig), {
	// For all available options, see:
	// https://www.npmjs.com/package/@sentry/webpack-plugin#options

	org: "ern-h4",

	project: "ern-marketing",

	// Suppress verbose source map upload logs
	silent: true,

	// For all available options, see:
	// https://docs.sentry.io/platforms/javascript/guides/nextjs/manual-setup/

	// Upload a larger set of source maps for prettier stack traces (increases build time)
	widenClientFileUpload: true,

	// Route browser requests to Sentry through a Next.js rewrite to circumvent ad-blockers.
	// This can increase your server load as well as your hosting bill.
	// Note: Check that the configured route will not match with your Next.js proxy, otherwise reporting of client-
	// side errors will fail.
	tunnelRoute: "/monitoring",

	// Suppress warnings for Next.js internal files that don't have source maps
	sourcemaps: {
		ignore: [
			"**/node_modules/**",
			"**/*_client-reference-manifest.js",
			"**/server-reference-manifest.*",
			"**/client-reference-manifest.*",
		],
	},

	webpack: {
		// Enables automatic instrumentation of Vercel Cron Monitors. (Does not yet work with App Router route handlers.)
		// See the following for more information:
		// https://docs.sentry.io/product/crons/
		// https://vercel.com/docs/cron-jobs
		automaticVercelMonitors: true,

		// Tree-shaking options for reducing bundle size
		treeshake: {
			// Automatically tree-shake Sentry logger statements to reduce bundle size
			removeDebugLogging: true,
		},
	},
});
