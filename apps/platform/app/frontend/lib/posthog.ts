import posthog from "posthog-js";

/**
 * Identify user by wallet address
 * Call this when a wallet connects and syncs successfully
 */
export function identifyWallet(
	address: string,
	properties?: Record<string, unknown>,
) {
	posthog.identify(address.toLowerCase(), {
		wallet_address: address.toLowerCase(),
		...properties,
	});
}

/**
 * Reset identity when wallet disconnects
 * This ensures the next user gets a fresh anonymous ID
 */
export function resetIdentity() {
	posthog.reset();
}

/**
 * Track a custom event
 */
export function trackEvent(
	event: string,
	properties?: Record<string, unknown>,
) {
	posthog.capture(event, properties);
}

// Event name constants for consistency
export const EVENTS = {
	// Wallet events
	WALLET_CONNECTED: "wallet_connected",
	WALLET_DISCONNECTED: "wallet_disconnected",
	WALLET_ADDRESS_CHANGED: "wallet_address_changed",

	// Deposit events
	DEPOSIT_INITIATED: "deposit_initiated",
	DEPOSIT_SUCCESS: "deposit_success",
	DEPOSIT_FAILED: "deposit_failed",

	// Withdrawal events
	WITHDRAW_INITIATED: "withdraw_initiated",
	WITHDRAW_SUCCESS: "withdraw_success",
	WITHDRAW_FAILED: "withdraw_failed",
	YIELD_CLAIMED: "yield_claimed",

	// Referral events
	REFERRAL_LINK_COPIED: "referral_link_copied",
	REFERRAL_LINK_SHARED: "referral_link_shared",
} as const;
