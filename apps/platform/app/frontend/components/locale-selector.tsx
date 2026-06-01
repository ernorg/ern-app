"use client";

import { usePage } from "@inertiajs/react";
import { Globe } from "@phosphor-icons/react";
import {
	DropdownMenu,
	DropdownMenuContent,
	DropdownMenuRadioGroup,
	DropdownMenuRadioItem,
	DropdownMenuTrigger,
} from "ui";
import { localizedPath } from "@/lib/locale";
import type { SharedProps } from "@/lib/types";

function stripLocaleFromPath(url: string, locales: string[]) {
	const [rawPath = "/", rawQuery] = url.split("?");
	const parts = rawPath.split("/").filter(Boolean);
	const first = parts[0]?.toLowerCase();
	const localeSet = new Set(locales.map((locale) => locale.toLowerCase()));

	if (first && localeSet.has(first)) {
		const remainder = `/${parts.slice(1).join("/")}`;
		const path = remainder === "/" ? "/" : remainder;
		const query = rawQuery ? `?${rawQuery}` : "";
		return { path, query };
	}

	const query = rawQuery ? `?${rawQuery}` : "";
	return { path: rawPath === "" ? "/" : rawPath, query };
}

export function LocaleSelector() {
	const page = usePage<SharedProps>();
	const currentLocale = page.props.current_locale ?? "en";
	const availableLocales = page.props.available_locales ?? [];
	const localeSwitcherEnabled = page.props.locale_switcher_enabled ?? false;
	const localeCodes = availableLocales.map((locale) => locale.code);
	const { path, query } = stripLocaleFromPath(page.url, localeCodes);

	if (!localeSwitcherEnabled || availableLocales.length <= 1) return null;

	function handleSelect(code: string) {
		if (code === currentLocale) return;
		const nextPath = localizedPath(path, code);
		window.location.assign(`${nextPath}${query}`);
	}

	return (
		<DropdownMenu>
			<DropdownMenuTrigger
				aria-label="Change language"
				className="ph-icon text-muted-foreground transition-colors hover:text-foreground"
			>
				<Globe className="size-5" />
			</DropdownMenuTrigger>
			<DropdownMenuContent align="end">
				<DropdownMenuRadioGroup
					value={currentLocale}
					onValueChange={handleSelect}
				>
					{availableLocales.map((locale) => (
						<DropdownMenuRadioItem key={locale.code} value={locale.code}>
							<span className="w-10 shrink-0 font-mono text-xs uppercase text-muted-foreground group-aria-checked/menu-radio-item:font-semibold">
								{locale.code}
							</span>
							{locale.label}
						</DropdownMenuRadioItem>
					))}
				</DropdownMenuRadioGroup>
			</DropdownMenuContent>
		</DropdownMenu>
	);
}
