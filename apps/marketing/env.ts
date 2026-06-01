import { createEnv } from "@t3-oss/env-nextjs";
import { z } from "zod";

export const env = createEnv({
	shared: {
		VERCEL_URL: z
			.string()
			.optional()
			.transform((v) => (v ? `https://${v}` : undefined)),
	},

	/**
	 * Server-side environment variables schema.
	 */
	server: {
		NODE_ENV: z
			.enum(["development", "test", "production"])
			.default("development"),
		VERCEL_ENV: z
			.enum(["development", "preview", "production"])
			.default("development"),
		ALCHEMY_API_KEY: z.string().default(""),
		CMS_API_URL: z.string().url().default("http://localhost:5003"),
		PLATFORM_URL: z.string().url().default("http://localhost:3000"),
		PLATFORM_JOBS_SECRET: z.string().min(1).optional(),
		PLATFORM_GEO_BYPASS_SECRET: z.string().min(1).optional(),
		MARKETING_REVALIDATION_SECRET: z.string().min(1).optional(),
	},

	/**
	 * Client-side environment variables schema.
	 * Prefix with `NEXT_PUBLIC_` to expose to the client.
	 */
	client: {
		NEXT_PUBLIC_CMS_URL: z
			.string()
			.url()
			.default(
				process.env.NODE_ENV === "production"
					? "https://cms.ern.app"
					: "http://localhost:5003",
			),
		NEXT_PUBLIC_SITE_URL: z.string().default("https://ern.app"),
		NEXT_PUBLIC_POSTHOG_KEY: z.string().default(""),
	},

	/**
	 * Destructure all variables from `process.env` to prevent tree-shaking.
	 */
	experimental__runtimeEnv: {
		VERCEL_URL: process.env.VERCEL_URL,
		NEXT_PUBLIC_CMS_URL: process.env.NEXT_PUBLIC_CMS_URL,
		NEXT_PUBLIC_SITE_URL: process.env.NEXT_PUBLIC_SITE_URL,
		NEXT_PUBLIC_POSTHOG_KEY: process.env.NEXT_PUBLIC_POSTHOG_KEY,
	},

	/**
	 * Run `build` or `dev` with `SKIP_ENV_VALIDATION` to skip env validation.
	 * Useful for Docker builds.
	 */
	skipValidation: !!process.env.SKIP_ENV_VALIDATION,

	/**
	 * Makes empty strings treated as undefined.
	 */
	emptyStringAsUndefined: true,
});

export const isProd = process.env.NODE_ENV === "production";
export const isDev = !isProd;
