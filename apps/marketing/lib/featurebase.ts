// Featurebase Messenger temporarily disabled. The SDK is no longer loaded
// (see components/shared/analytics.tsx) so calls to openMessenger are no-ops.
// Helper kept in place to make re-enabling trivial.

declare global {
	interface Window {
		Featurebase?: (...args: unknown[]) => void;
	}
}

export function openMessenger() {
	if (typeof window !== "undefined" && window.Featurebase) {
		window.Featurebase("show");
	}
}
