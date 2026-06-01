"use client";

import { usePage } from "@inertiajs/react";
import { useCallback, useEffect, useRef, useState } from "react";
import { useAccount } from "wagmi";
import { EVENTS, resetIdentity, trackEvent } from "@/lib/posthog";
import { apiFetch, setCsrfToken } from "@/lib/utils";
import { useWallet } from "./wallet-context";

interface Wallet {
	id: number;
	address: string;
	referral_code: string;
	admin: boolean;
}

declare global {
	interface Window {
		turnstile?: {
			render: (
				element: HTMLElement,
				options: {
					sitekey: string;
					callback: (token: string) => void;
					"error-callback": () => void;
					size: string;
				},
			) => string;
			reset: (widgetId: string) => void;
			remove: (widgetId: string) => void;
		};
	}
}

export function WalletSync() {
	const { address, connector, isConnected } = useAccount();
	const { wallet, setWallet } = useWallet();
	const { props } = usePage<{
		turnstile_site_key?: string;
		turnstile_enabled?: boolean;
	}>();
	const wasConnectedRef = useRef<boolean>(false);
	const syncingAddressRef = useRef<string | null>(null);
	const clearingSessionPromiseRef = useRef<Promise<void> | null>(null);
	const turnstileWidgetId = useRef<string | null>(null);
	const turnstileTokenRef = useRef<string | null>(null);
	const [turnstileLoaded, setTurnstileLoaded] = useState(false);

	// Load Turnstile script only if enabled
	useEffect(() => {
		if (turnstileLoaded || typeof window === "undefined") return;
		if (!props.turnstile_enabled || !props.turnstile_site_key) return;

		// Check if script already loaded
		const existingScript = document.querySelector(
			'script[src*="challenges.cloudflare.com"]',
		);
		if (existingScript) {
			if (window.turnstile) {
				setTurnstileLoaded(true);
				return;
			}
			const handleLoad = () => setTurnstileLoaded(true);
			existingScript.addEventListener("load", handleLoad, { once: true });
			return () => existingScript.removeEventListener("load", handleLoad);
		}

		const script = document.createElement("script");
		script.src =
			"https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit";
		script.async = true;
		script.defer = true;
		script.onload = () => setTurnstileLoaded(true);
		document.head.appendChild(script);
	}, [turnstileLoaded, props.turnstile_enabled, props.turnstile_site_key]);

	const getTurnstileToken = useCallback((): Promise<string | null> => {
		return new Promise((resolve) => {
			// Skip Turnstile if disabled via config or if site key not configured
			const siteKey = props.turnstile_site_key;
			const enabled = props.turnstile_enabled;
			if (!enabled || !siteKey) {
				console.log("Turnstile disabled or site key not configured");
				resolve(null);
				return;
			}

			if (!window.turnstile) {
				console.log("Turnstile not loaded or window.turnstile not available");
				resolve(null);
				return;
			}

			if (!turnstileLoaded) {
				setTurnstileLoaded(true);
			}

			// Create a temporary container for the widget
			const container = document.createElement("div");
			container.style.display = "none";
			document.body.appendChild(container);

			try {
				const widgetId = window.turnstile.render(container, {
					sitekey: siteKey,
					callback: (token: string) => {
						turnstileTokenRef.current = token;
						// Clean up widget after getting token
						setTimeout(() => {
							if (window.turnstile && widgetId) {
								window.turnstile.remove(widgetId);
							}
							document.body.removeChild(container);
						}, 100);
						resolve(token);
					},
					"error-callback": () => {
						document.body.removeChild(container);
						console.log("Turnstile error callback");
						resolve(null);
					},
					size: "invisible",
				});

				turnstileWidgetId.current = widgetId;
			} catch (error) {
				document.body.removeChild(container);
				console.error("Turnstile error:", error);
				resolve(null);
			}
		});
	}, [props.turnstile_enabled, props.turnstile_site_key, turnstileLoaded]);

	const waitForTurnstile = useCallback(async (): Promise<boolean> => {
		const enabled = !!props.turnstile_enabled && !!props.turnstile_site_key;
		if (!enabled) return false;

		if (window.turnstile) {
			if (!turnstileLoaded) {
				setTurnstileLoaded(true);
			}
			return true;
		}

		await new Promise<void>((resolve) => {
			const start = Date.now();
			const timeoutMs = 8000;
			const intervalMs = 200;

			const tick = () => {
				if (window.turnstile) {
					setTurnstileLoaded(true);
					resolve();
					return;
				}
				if (Date.now() - start >= timeoutMs) {
					resolve();
					return;
				}
				setTimeout(tick, intervalMs);
			};

			tick();
		});

		return !!window.turnstile;
	}, [props.turnstile_enabled, props.turnstile_site_key, turnstileLoaded]);

	useEffect(() => {
		const wasConnected = wasConnectedRef.current;
		const isNowConnected = isConnected && !!address;

		// Track connection state for next render
		wasConnectedRef.current = isNowConnected;

		if (!isConnected || !address) {
			if (wasConnected) {
				// Track disconnect and reset PostHog identity
				// Only fires during connected→disconnected transition, not on every render
				trackEvent(EVENTS.WALLET_DISCONNECTED);
				resetIdentity();
				const clearSessionPromise = apiFetch("/api/wallets/disconnect", {
					method: "POST",
				})
					.then(() => undefined)
					.catch((error) => {
						console.error("Error clearing wallet session:", error);
					})
					.finally(() => {
						if (clearingSessionPromiseRef.current === clearSessionPromise) {
							clearingSessionPromiseRef.current = null;
						}
					});
				clearingSessionPromiseRef.current = clearSessionPromise;
			}

			// Reset wallet context and syncing state when disconnected
			syncingAddressRef.current = null;
			setWallet(null);
			return;
		}

		// If wallet address changed, reset wallet context
		if (
			wallet !== null &&
			wallet.address.toLowerCase() !== address.toLowerCase()
		) {
			syncingAddressRef.current = null;
			setWallet(null);
		}

		// Skip if we've already synced this address (wallet in context matches)
		// or if we're currently syncing this address (prevents duplicate requests)
		// Use case-insensitive comparison since Ethereum addresses are hex
		if (
			wallet?.address.toLowerCase() === address.toLowerCase() ||
			syncingAddressRef.current?.toLowerCase() === address.toLowerCase()
		)
			return;

		// Mark that we're syncing this address
		syncingAddressRef.current = address;

		// Get Turnstile token then create wallet
		const createWallet = async () => {
			const isCurrentSyncAddress = () =>
				syncingAddressRef.current?.toLowerCase() === address.toLowerCase();

			// Prevent POST /api/wallets/disconnect from racing with POST /api/wallets.
			const pendingSessionClear = clearingSessionPromiseRef.current;
			if (pendingSessionClear) {
				await pendingSessionClear;
			}
			if (!isCurrentSyncAddress()) return;

			await waitForTurnstile();
			// Get Turnstile token (returns null in development or if not configured)
			const turnstileToken = await getTurnstileToken();
			if (!isCurrentSyncAddress()) return;

			// Call the API to create or get the wallet
			apiFetch("/api/wallets", {
				method: "POST",
				body: JSON.stringify({
					address,
					...(turnstileToken && { turnstile_token: turnstileToken }),
				}),
			})
				.then(async (response) => {
					if (!response.ok) {
						console.error("Failed to sync wallet:", response.statusText);
						syncingAddressRef.current = null;
						return;
					}
					// Store wallet data in context
					const data = await response.json();
					// Update CSRF token meta tag with the new token after session reset
					if (data.csrf_token) {
						setCsrfToken(data.csrf_token);
					}
					if (!isCurrentSyncAddress()) return;

					trackEvent(EVENTS.WALLET_CONNECTED, {
						wallet_client: connector?.name ?? "unknown",
					});
					setWallet(data as Wallet);
				})
				.catch((error) => {
					console.error("Error syncing wallet:", error);
					syncingAddressRef.current = null;
				});
		};

		createWallet();
	}, [
		address,
		isConnected,
		connector,
		wallet,
		setWallet,
		getTurnstileToken,
		waitForTurnstile,
	]);

	return null;
}
