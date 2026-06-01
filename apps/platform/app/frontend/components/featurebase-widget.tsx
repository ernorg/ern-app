"use client";

// Featurebase Messenger temporarily disabled. This component is no longer
// mounted (see entrypoints/inertia.tsx, entrypoints/inertia-admin.tsx) and
// the toggle/open/close helpers are unused. Kept in place to make
// re-enabling trivial.

import { useEffect, useState } from "react";

type FeaturebaseCallable = {
	(method: string, options?: unknown): void;
	q?: unknown[];
};

declare global {
	interface Window {
		Featurebase?: FeaturebaseCallable;
	}
}

/**
 * Featurebase Messenger component
 * Loads the Featurebase SDK lazily for better performance.
 */
export function FeaturebaseWidget() {
	const [loaded, setLoaded] = useState(false);
	const featurebaseAppId = import.meta.env.VITE_FEATUREBASE_APP_ID;

	useEffect(() => {
		if (loaded || typeof window === "undefined" || !featurebaseAppId) return;

		if (document.getElementById("featurebase-sdk")) {
			window.Featurebase?.("boot", {
				appId: featurebaseAppId,
				alignment: "right",
				horizontalPadding: 20,
				verticalPadding: 20,
			});
			setLoaded(true);
			return;
		}

		if (typeof window.Featurebase !== "function") {
			const featurebase: FeaturebaseCallable = (
				method: string,
				options?: unknown,
			) => {
				featurebase.q = featurebase.q || [];
				featurebase.q.push([method, options]);
			};
			window.Featurebase = featurebase;
		}

		const existingScript = document.getElementsByTagName("script")[0];
		const script = document.createElement("script");
		script.id = "featurebase-sdk";
		script.async = true;
		script.src = "https://do.featurebase.app/js/sdk.js";
		script.onload = () => {
			window.Featurebase?.("boot", {
				appId: featurebaseAppId,
				alignment: "right",
				horizontalPadding: 20,
				verticalPadding: 20,
			});
			setLoaded(true);
		};
		existingScript?.parentNode?.insertBefore(script, existingScript);
	}, [loaded]);

	return null;
}

/**
 * Opens the Featurebase widget.
 * Can be called from anywhere in the app
 */
export function openFeaturebase() {
	if (typeof window !== "undefined" && window.Featurebase) {
		window.Featurebase("show");
	}
}

/**
 * Closes the Featurebase widget.
 * Can be called from anywhere in the app
 */
export function closeFeaturebase() {
	if (typeof window !== "undefined" && window.Featurebase) {
		window.Featurebase("hide");
	}
}

/**
 * Toggles the Featurebase widget open/closed.
 * Can be called from anywhere in the app
 */
export function toggleFeaturebase() {
	if (typeof window !== "undefined" && window.Featurebase) {
		window.Featurebase("show");
	}
}
