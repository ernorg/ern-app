import * as Sentry from "@sentry/nextjs";
import posthog from "posthog-js";

const posthogKey = process.env.NEXT_PUBLIC_POSTHOG_KEY;
const sentryDsn = process.env.NEXT_PUBLIC_SENTRY_DSN;

Sentry.init({
	dsn: sentryDsn,
	sendDefaultPii: true,
	tracesSampleRate: process.env.NODE_ENV === "development" ? 1.0 : 0.1,
	enableLogs: true,
});

if (posthogKey) {
	posthog.init(posthogKey, {
		api_host: "https://d.ern.app",
		ui_host: "https://us.posthog.com",
		defaults: "2025-11-30",
		capture_pageview: true,
		capture_pageleave: true,
	});
}

// Sentry navigation instrumentation
export const onRouterTransitionStart = Sentry.captureRouterTransitionStart;
