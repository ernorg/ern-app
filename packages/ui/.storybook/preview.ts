import { withThemeByClassName } from "@storybook/addon-themes";
import type { Preview } from "@storybook/react-vite";
import "../src/styles.css";

const systemTheme =
	typeof window !== "undefined" &&
	window.matchMedia("(prefers-color-scheme: dark)").matches
		? "dark"
		: "light";

const preview: Preview = {
	parameters: {
		controls: {
			matchers: {
				color: /(background|color)$/i,
				date: /Date$/i,
			},
		},

		a11y: {
			// 'todo' - show a11y violations in the test UI only
			// 'error' - fail CI on a11y violations
			// 'off' - skip a11y checks entirely
			test: "todo",
		},

		options: {
			storySort: {
				order: [
					"Marketing",
					[
						"Homepage",
						[
							"Page",
							"Navbar",
							"Hero",
							"App Showcase",
							"Yield Simulator",
							"Trust Proof",
							"News Feed",
							"FAQ",
							"CTA",
						],
						"Share & Earn",
						["Page"],
						"Layout",
						["Footer"],
					],
					"Components",
					[
						"Actions",
						"Forms",
						"Display",
						"Feedback",
						"Navigation",
						"Overlay",
						"Layout",
					],
				],
			},
		},
	},

	decorators: [
		withThemeByClassName({
			themes: {
				light: "",
				dark: "dark",
			},
			defaultTheme: systemTheme,
		}),
	],
};

export default preview;
