"use client";

import { Moon, Sun } from "@phosphor-icons/react";
import { useTheme } from "@/components/theme-provider";

export function ThemeToggle() {
	const { resolvedTheme, setTheme } = useTheme();
	const isDark = resolvedTheme === "dark";

	return (
		<button
			aria-label={isDark ? "Switch to light mode" : "Switch to dark mode"}
			className="ph-icon text-muted-foreground transition-colors hover:text-foreground"
			onClick={() => setTheme(isDark ? "light" : "dark")}
			type="button"
		>
			{isDark ? <Sun className="size-5" /> : <Moon className="size-5" />}
		</button>
	);
}
