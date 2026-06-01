import { env } from "@/env";

/**
 * Header used to bypass the Cloudflare geo-block Worker on `use.ern.app`.
 * The Worker checks for this header (matched constant-time against its
 * GEO_BYPASS_SECRET) and, if valid, passes the request through to origin.
 *
 * Keep in sync with the Worker implementation and with
 * PLATFORM_GEO_BYPASS_SECRET in Vercel.
 */
const GEO_BYPASS_HEADER = "X-Ern-Geo-Bypass";

/**
 * Returns the geo-bypass header for server-to-server fetches that traverse
 * the geo-block Worker. Returns an empty object locally when the secret is
 * not configured, so `fetch` calls keep working in development without
 * extra setup.
 *
 * Usage:
 *
 *   const response = await fetch(url, {
 *     headers: { ...geoBypassHeader(), "Content-Type": "application/json" },
 *   });
 */
export function geoBypassHeader(): Record<string, string> {
	if (!env.PLATFORM_GEO_BYPASS_SECRET) {
		return {};
	}

	return { [GEO_BYPASS_HEADER]: env.PLATFORM_GEO_BYPASS_SECRET };
}

/**
 * Throws when `response` does not carry a JSON content-type. Use before
 * `response.json()` on fetches that traverse gateways which may return
 * HTML interstitials (auth walls, CDN challenges, the geo-block Worker's
 * soft-block page, etc.) with a 2xx status.
 *
 * Without this guard, the HTML body is silently accepted by Next.js'
 * fetch cache and only blows up later inside JSON.parse — by which point
 * the bad response is pinned under the associated revalidation tag.
 */
export function assertJsonResponse(response: Response, context: string): void {
	const contentType = response.headers.get("content-type") ?? "";
	if (!contentType.toLowerCase().includes("application/json")) {
		throw new Error(
			`Unexpected content-type for ${context}: ${contentType || "missing"}`,
		);
	}
}
