import path from "node:path";
import tailwindcss from "@tailwindcss/vite";
import react from "@vitejs/plugin-react";
import { defineConfig } from "vite";
import RubyPlugin from "vite-plugin-ruby";

export default defineConfig({
	resolve: {
		dedupe: ["react", "react-dom", "@radix-ui/react-dialog", "vaul"],
		alias: {
			"@abis": path.resolve(import.meta.dirname, "./abis"),
			"@contracts": path.resolve(import.meta.dirname, "./contracts"),
			// Resolve @ui/* aliases used by packages/ui components
			"@ui": path.resolve(import.meta.dirname, "../../packages/ui/src"),
		},
	},
	ssr: {
		// prebuilds ssr.js so we can drop node_modules from the resulting container
		noExternal: true,
	},
	optimizeDeps: {
		include: ["@reown/appkit", "@reown/appkit-adapter-wagmi"],
	},
	server: {
		watch: {
			usePolling: false,
			interval: 100,
		},
		hmr: {
			overlay: true,
		},
		fs: {
			allow: [
				path.resolve(import.meta.dirname, "../../packages/ui"),
				path.resolve(import.meta.dirname, "../../node_modules"),
			],
		},
	},
	plugins: [
		react({
			babel: {
				plugins: ["babel-plugin-react-compiler"],
			},
		}),
		tailwindcss(),
		RubyPlugin(),
	],
	build: {
		sourcemap: false,
	},
});
