import { withPayload } from "@payloadcms/next/withPayload";

/** @type {import('next').NextConfig} */
const nextConfig = {
	// Required for Docker deployment
	output: "standalone",
	// Transpile the UI package since it uses TypeScript source directly
	transpilePackages: ["ui"],
	// Ignore TypeScript errors in Payload's generated files during build
	typescript: {
		ignoreBuildErrors: true,
	},
	webpack: (webpackConfig) => {
		webpackConfig.resolve.extensionAlias = {
			".cjs": [".cts", ".cjs"],
			".js": [".ts", ".tsx", ".js", ".jsx"],
			".mjs": [".mts", ".mjs"],
		};

		return webpackConfig;
	},
};

export default withPayload(nextConfig, { devBundleServerPackages: false });
