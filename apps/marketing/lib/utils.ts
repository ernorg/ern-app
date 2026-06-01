import { defineConfig } from "cva";
import { extendTailwindMerge } from "tailwind-merge";

const customTwMerge = extendTailwindMerge({});

export const { cva, cx, compose } = defineConfig({
	hooks: {
		onComplete: (className) => customTwMerge(className),
	},
});

// Legacy cn function for backwards compatibility
export const cn = cx;

export type { VariantProps } from "cva";
