"use client";

import { Eyebrow } from "ui";
import type { FooterTranslations } from "@/lib/types";
// Featurebase contact CTA temporarily disabled.
// import { toggleFeaturebase } from "./featurebase-widget";
import { LocaleSelector } from "./locale-selector";

interface AppFooterProps {
	translations: FooterTranslations;
}

export function AppFooter({ translations }: AppFooterProps) {
	const currentYear = new Date().getFullYear();

	return (
		<footer className="mt-8 w-full bg-background py-6 sm:mt-12 sm:py-8">
			<div className="mx-auto max-w-7xl px-3 sm:px-6 lg:px-8">
				<div className="flex flex-col gap-4 sm:flex-row sm:items-center sm:justify-between">
					{/* Left: copyright + legal */}
					<div className="flex flex-wrap items-center gap-x-6 gap-y-2">
						<Eyebrow as="p" size="sm">
							{translations.copyright.replace("{year}", String(currentYear))}
						</Eyebrow>
						<nav aria-label="Legal" className="flex items-center gap-x-6">
							<a
								href="https://ern.app/terms"
								target="_blank"
								rel="noopener noreferrer"
								className="group"
							>
								<Eyebrow as="span" interactive size="sm">
									{translations.terms}
								</Eyebrow>
							</a>
							<a
								href="https://ern.app/privacy-policy"
								target="_blank"
								rel="noopener noreferrer"
								className="group"
							>
								<Eyebrow as="span" interactive size="sm">
									{translations.privacy}
								</Eyebrow>
							</a>
							{/* Featurebase contact CTA temporarily disabled.
							<button
								type="button"
								onClick={toggleFeaturebase}
								className="group cursor-pointer"
							>
								<Eyebrow as="span" interactive size="sm">
									{translations.contact}
								</Eyebrow>
							</button>
							*/}
						</nav>
					</div>

					{/* Right: resources + social + locale */}
					<div className="flex items-center gap-4">
						<nav aria-label="Resources" className="flex items-center gap-x-4">
							<a
								href="https://github.com/ernorg/audits/"
								target="_blank"
								rel="noopener noreferrer"
								className="group"
							>
								<Eyebrow as="span" interactive size="sm">
									{translations.audit}
								</Eyebrow>
							</a>
							<a
								href="https://docs.ern.app"
								target="_blank"
								rel="noopener noreferrer"
								className="group"
							>
								<Eyebrow as="span" interactive size="sm">
									{translations.documentation}
								</Eyebrow>
							</a>
						</nav>
						<a
							href="https://x.com/ernapp"
							target="_blank"
							rel="noopener noreferrer"
							className="group"
						>
							<Eyebrow
								as="span"
								className="transition-colors group-hover:text-foreground"
								size="sm"
							>
								X (Twitter)
							</Eyebrow>
						</a>
						<a
							href="https://t.me/ernofficial"
							target="_blank"
							rel="noopener noreferrer"
							className="group"
						>
							<Eyebrow
								as="span"
								className="transition-colors group-hover:text-foreground"
								size="sm"
							>
								Telegram
							</Eyebrow>
						</a>
						<LocaleSelector />
					</div>
				</div>
			</div>
		</footer>
	);
}
