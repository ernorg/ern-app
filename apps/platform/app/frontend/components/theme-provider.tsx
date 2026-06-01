"use client";

import {
	createContext,
	useCallback,
	useContext,
	useEffect,
	useMemo,
	useState,
} from "react";

type Theme = "light" | "dark" | "system";

interface ThemeContext {
	theme: Theme;
	resolvedTheme: "light" | "dark";
	setTheme: (theme: Theme) => void;
	toggleTheme: () => void;
}

const ThemeCtx = createContext<ThemeContext | null>(null);

function getSystemTheme(): "light" | "dark" {
	if (typeof window === "undefined") return "light";
	return window.matchMedia("(prefers-color-scheme: dark)").matches
		? "dark"
		: "light";
}

function getStoredTheme(): Theme {
	if (typeof window === "undefined") return "system";
	const stored = localStorage.getItem("theme");
	// Normalize stale "system" string — only "light" and "dark" are valid stored values
	if (stored === "system") {
		localStorage.removeItem("theme");
		return "system";
	}
	if (stored === "light" || stored === "dark") return stored;
	return "system";
}

function applyTheme(resolved: "light" | "dark") {
	const root = document.documentElement;
	if (resolved === "dark") {
		root.classList.add("dark");
	} else {
		root.classList.remove("dark");
	}
}

export function ThemeProvider({ children }: { children: React.ReactNode }) {
	const [theme, setThemeState] = useState<Theme>(getStoredTheme);
	const [systemPreference, setSystemPreference] = useState<"light" | "dark">(
		getSystemTheme,
	);

	const resolvedTheme = theme === "system" ? systemPreference : theme;

	const setTheme = useCallback((t: Theme) => {
		setThemeState(t);
		if (t === "system") {
			localStorage.removeItem("theme");
		} else {
			localStorage.setItem("theme", t);
		}
	}, []);

	// Cycle: light → dark → system → light
	const toggleTheme = useCallback(() => {
		const next: Record<Theme, Theme> = {
			light: "dark",
			dark: "system",
			system: "light",
		};
		setThemeState((prev) => {
			const t = next[prev];
			if (t === "system") localStorage.removeItem("theme");
			else localStorage.setItem("theme", t);
			return t;
		});
	}, []);

	// Apply theme class on changes
	useEffect(() => {
		applyTheme(resolvedTheme);
	}, [resolvedTheme]);

	// Listen for system preference changes — always track, used when theme === "system"
	useEffect(() => {
		const mq = window.matchMedia("(prefers-color-scheme: dark)");
		const handler = (e: MediaQueryListEvent) => {
			setSystemPreference(e.matches ? "dark" : "light");
		};
		mq.addEventListener("change", handler);
		return () => mq.removeEventListener("change", handler);
	}, []);

	const value = useMemo(
		() => ({ theme, resolvedTheme, setTheme, toggleTheme }),
		[theme, resolvedTheme, setTheme, toggleTheme],
	);

	return <ThemeCtx value={value}>{children}</ThemeCtx>;
}

export function useTheme() {
	const ctx = useContext(ThemeCtx);
	if (!ctx) throw new Error("useTheme must be used within ThemeProvider");
	return ctx;
}
