import posthog from "posthog-js";

/**
 * PostHog event constants for type-safe tracking
 */
export const EVENTS = {
	CTA_CLICKED: "cta_clicked",
	DOCS_VIEWED: "docs_viewed",
	APP_LINK_CLICKED: "app_link_clicked",
	PAGE_VIEWED: "page_viewed",
} as const;

export type EventName = (typeof EVENTS)[keyof typeof EVENTS];

/**
 * Track a custom event with PostHog
 */
export function trackEvent(
	event: EventName | string,
	properties?: Record<string, unknown>,
) {
	if (typeof window !== "undefined") {
		posthog.capture(event, properties);
	}
}

/**
 * Identify a user in PostHog
 */
export function identifyUser(
	userId: string,
	properties?: Record<string, unknown>,
) {
	if (typeof window !== "undefined") {
		posthog.identify(userId, properties);
	}
}

/**
 * Reset PostHog user (on logout)
 */
export function resetUser() {
	if (typeof window !== "undefined") {
		posthog.reset();
	}
}
