import react from "@vitejs/plugin-react";
import tsconfigPaths from "vite-tsconfig-paths";
import { defineConfig } from "vitest/config";

export default defineConfig({
	plugins: [tsconfigPaths(), react()],
	test: {
		environment: "jsdom",
		setupFiles: ["./vitest.setup.ts"],
		include: ["tests/int/**/*.int.spec.ts"],
		pool: "threads",
		poolOptions: {
			threads: {
				maxThreads: 4,
				minThreads: 1,
			},
		},
	},
});
