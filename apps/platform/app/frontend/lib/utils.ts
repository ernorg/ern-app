export { cn } from "ui";

/**
 * Format a USD value into a compact display string ($1.2M, $45.3K, or $123.00).
 */
export function formatUsdCompact(value: number | string | null): string {
	const usd = Number(value) || 0;
	if (usd >= 1_000_000) return `$${(usd / 1_000_000).toFixed(1)}M`;
	if (usd >= 1_000) return `$${(usd / 1_000).toFixed(1)}K`;
	return new Intl.NumberFormat("en-US", {
		style: "currency",
		currency: "USD",
		minimumFractionDigits: 2,
		maximumFractionDigits: 2,
	}).format(usd);
}

const CSRF_STORAGE_KEY = "ern:csrf-token";
const CSRF_CHANNEL_NAME = "ern:csrf";
const INVALID_CSRF_CODE = "invalid_csrf_token";

let csrfTokenCache: string | undefined;
let csrfSyncInitialized = false;
let csrfBroadcastChannel: BroadcastChannel | null = null;

function inBrowser(): boolean {
	return typeof window !== "undefined" && typeof document !== "undefined";
}

function readMetaCsrfToken(): string | undefined {
	return document.querySelector<HTMLMetaElement>('meta[name="csrf-token"]')
		?.content;
}

function writeMetaCsrfToken(token: string): void {
	document
		.querySelector<HTMLMetaElement>('meta[name="csrf-token"]')
		?.setAttribute("content", token);
}

function initializeCsrfSync(): void {
	if (!inBrowser() || csrfSyncInitialized) return;

	csrfSyncInitialized = true;

	window.addEventListener("storage", (event) => {
		if (event.key !== CSRF_STORAGE_KEY || !event.newValue) return;
		setCsrfToken(event.newValue, { persist: false, broadcast: false });
	});

	if ("BroadcastChannel" in window) {
		csrfBroadcastChannel = new BroadcastChannel(CSRF_CHANNEL_NAME);
		csrfBroadcastChannel.onmessage = (event) => {
			if (typeof event.data !== "string" || event.data.length === 0) return;
			setCsrfToken(event.data, { persist: false, broadcast: false });
		};
	}
}

/**
 * Update CSRF token in all frontend stores.
 */
export function setCsrfToken(
	token: string,
	options: { persist?: boolean; broadcast?: boolean } = {},
): void {
	if (!inBrowser() || !token) return;

	const { persist = true, broadcast = true } = options;
	initializeCsrfSync();

	csrfTokenCache = token;
	writeMetaCsrfToken(token);

	if (persist) {
		localStorage.setItem(CSRF_STORAGE_KEY, token);
	}

	if (broadcast) {
		csrfBroadcastChannel?.postMessage(token);
	}
}

/**
 * Get the latest CSRF token from in-memory cache, shared storage, or meta tag.
 */
export function getCsrfToken(): string | undefined {
	if (!inBrowser()) return undefined;

	initializeCsrfSync();

	if (csrfTokenCache) return csrfTokenCache;

	const storedToken = localStorage.getItem(CSRF_STORAGE_KEY);
	if (storedToken) {
		csrfTokenCache = storedToken;
		writeMetaCsrfToken(storedToken);
		return storedToken;
	}

	const metaToken = readMetaCsrfToken();
	if (metaToken) {
		csrfTokenCache = metaToken;
	}

	return metaToken;
}

function isCsrfRefreshEndpoint(url: string): boolean {
	if (!inBrowser()) return false;

	try {
		const pathname = new URL(url, window.location.origin).pathname;
		return pathname === "/api/csrf";
	} catch {
		return url === "/api/csrf";
	}
}

async function isInvalidCsrfResponse(response: Response): Promise<boolean> {
	if (response.status !== 403 && response.status !== 422) return false;

	let payload = "";
	try {
		payload = await response.clone().text();
	} catch {
		return false;
	}

	if (!payload) return false;

	try {
		const parsed = JSON.parse(payload) as { code?: string; error?: string };
		if (parsed.code === INVALID_CSRF_CODE) return true;
		return (
			typeof parsed.error === "string" &&
			/csrf|authenticity/i.test(parsed.error)
		);
	} catch {
		return /csrf|authenticity/i.test(payload);
	}
}

/**
 * Refresh CSRF token from backend endpoint.
 */
export async function refreshCsrfToken(): Promise<string> {
	if (!inBrowser()) {
		throw new Error("Cannot refresh CSRF token outside browser context");
	}

	const response = await fetch("/api/csrf", {
		method: "GET",
		credentials: "include",
		headers: {
			Accept: "application/json",
		},
	});

	if (!response.ok) {
		throw new Error(`Failed to refresh CSRF token (${response.status})`);
	}

	const data = (await response.json()) as { csrf_token?: string };
	if (!data.csrf_token) {
		throw new Error("CSRF refresh response did not contain csrf_token");
	}

	setCsrfToken(data.csrf_token);
	return data.csrf_token;
}

/**
 * Fetch wrapper that automatically includes CSRF token for non-GET requests.
 * Use this for all API calls to Rails endpoints.
 */
export async function apiFetch(
	url: string,
	options: RequestInit = {},
	hasRetried = false,
): Promise<Response> {
	const method = options.method?.toUpperCase() ?? "GET";
	const isModifyingRequest = method !== "GET" && method !== "HEAD";
	const headers = new Headers(options.headers);

	// Add CSRF token for non-GET/HEAD requests
	if (isModifyingRequest) {
		const csrfToken = getCsrfToken();
		if (csrfToken) {
			headers.set("X-CSRF-Token", csrfToken);
		}
	}

	// Add Content-Type header for requests with JSON body
	if (
		options.body &&
		typeof options.body === "string" &&
		!headers.has("Content-Type")
	) {
		headers.set("Content-Type", "application/json");
	}

	const response = await fetch(url, {
		...options,
		headers,
		credentials: options.credentials ?? "include",
	});

	if (hasRetried || !isModifyingRequest || isCsrfRefreshEndpoint(url)) {
		return response;
	}

	const shouldRetry = await isInvalidCsrfResponse(response);
	if (!shouldRetry) {
		return response;
	}

	try {
		await refreshCsrfToken();
	} catch {
		return response;
	}

	return apiFetch(url, options, true);
}
