"use client";

import { Moon, Sun } from "@phosphor-icons/react";

interface ThemeToggleProps {
	/** Whether the current theme is dark */
	isDark: boolean;
	/** Callback when the toggle is clicked */
	onToggle: () => void;
	/** Disable the toggle (e.g. before hydration) */
	disabled?: boolean;
}

function ThemeToggle({ isDark, onToggle, disabled }: ThemeToggleProps) {
	return (
		<button
			aria-label={isDark ? "Switch to light mode" : "Switch to dark mode"}
			className="ph-icon text-muted-foreground transition-colors hover:text-foreground"
			disabled={disabled}
			onClick={onToggle}
			type="button"
		>
			{isDark ? <Sun className="size-5" /> : <Moon className="size-5" />}
		</button>
	);
}

export { ThemeToggle, type ThemeToggleProps };
