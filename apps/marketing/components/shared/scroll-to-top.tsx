"use client";

import { usePathname } from "next/navigation";
import { useEffect } from "react";

/**
 * Scrolls to top of page when navigating between routes.
 * Place this component in the root layout.
 */
export default function ScrollToTop() {
	const pathname = usePathname();

	// biome-ignore lint/correctness/useExhaustiveDependencies: pathname triggers scroll on route change
	useEffect(() => {
		// Only scroll to top if there's no hash in the URL
		if (!window.location.hash) {
			window.scrollTo({ top: 0, behavior: "instant" });
		}
	}, [pathname]);

	return null;
}
