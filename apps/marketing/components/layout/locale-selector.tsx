"use client";

import { Globe } from "@phosphor-icons/react";
import {
	DropdownMenu,
	DropdownMenuContent,
	DropdownMenuRadioGroup,
	DropdownMenuRadioItem,
	DropdownMenuTrigger,
} from "@ui/components/ui/dropdown-menu";
import { ScrollArea } from "@ui/components/ui/scroll-area";
import { useSearchParams } from "next/navigation";
import { useLocale, useTranslations } from "next-intl";
import { usePathname, useRouter } from "@/i18n/navigation";
import { type Locale, localeNames, locales, resolveLocale } from "@/lib/i18n";

function getLocaleCode(locale: Locale): string {
	if (locale === "pt-pt") return "pt";
	return locale;
}

export function LocaleSelector() {
	const locale = resolveLocale(useLocale());
	const t = useTranslations();
	const router = useRouter();
	const pathname = usePathname();
	const searchParams = useSearchParams();

	function handleSelect(newLocale: string) {
		const typedLocale = newLocale as Locale;
		if (typedLocale === locale) return;

		const query = searchParams.toString();
		const currentPath = pathname ?? "/";
		const href = query ? `${currentPath}?${query}` : currentPath;
		const hash = typeof window !== "undefined" ? window.location.hash : "";
		const hrefWithHash = `${href}${hash}`;

		router.replace(hrefWithHash, { locale: typedLocale });
	}

	return (
		<DropdownMenu>
			<DropdownMenuTrigger
				aria-label={t("common_change_language")}
				className="ph-icon text-muted-foreground transition-colors hover:text-foreground"
			>
				<Globe className="size-5" />
			</DropdownMenuTrigger>
			<DropdownMenuContent align="end" className="w-auto p-0">
				<ScrollArea className="max-h-80">
					<div className="p-1">
						<DropdownMenuRadioGroup value={locale} onValueChange={handleSelect}>
							{locales.map((l) => (
								<DropdownMenuRadioItem key={l} value={l}>
									<span className="w-10 shrink-0 font-mono text-xs uppercase text-muted-foreground group-aria-checked/dropdown-menu-radio-item:font-semibold">
										{getLocaleCode(l)}
									</span>
									{localeNames[l]}
								</DropdownMenuRadioItem>
							))}
						</DropdownMenuRadioGroup>
					</div>
				</ScrollArea>
			</DropdownMenuContent>
		</DropdownMenu>
	);
}
