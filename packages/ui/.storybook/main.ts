import type { StorybookConfig } from "@storybook/react-vite";
import tailwindcss from "@tailwindcss/vite";

const config: StorybookConfig = {
	stories: ["../src/**/*.mdx", "../src/**/*.stories.@(js|jsx|mjs|ts|tsx)"],
	addons: [
		"@chromatic-com/storybook",
		"@storybook/addon-vitest",
		"@storybook/addon-a11y",
		"@storybook/addon-docs",
		"@storybook/addon-themes",
	],
	framework: "@storybook/react-vite",
	async viteFinal(config) {
		const { mergeConfig } = await import("vite");
		return mergeConfig(config, {
			plugins: [tailwindcss()],
			optimizeDeps: {
				include: ["@phosphor-icons/react"],
			},
		});
	},
};
export default config;
