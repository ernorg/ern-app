"use client";

import { ThemeToggle as ThemeToggleUI } from "@ui/components/ui/theme-toggle";
import { useTheme } from "next-themes";
import { useEffect, useState } from "react";

export function ThemeToggle() {
	const { resolvedTheme, setTheme } = useTheme();
	const [mounted, setMounted] = useState(false);

	useEffect(() => setMounted(true), []);

	return (
		<ThemeToggleUI
			disabled={!mounted}
			isDark={mounted ? resolvedTheme === "dark" : false}
			onToggle={() => setTheme(resolvedTheme === "dark" ? "light" : "dark")}
		/>
	);
}
