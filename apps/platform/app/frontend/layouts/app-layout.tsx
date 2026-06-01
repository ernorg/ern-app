import type { ReactNode } from "react";
import { AppFooter } from "@/components/app-footer";
import { AppHeader } from "@/components/app-header";
import { WalletSync } from "@/components/wallet-sync";
import { WelcomeOverlay } from "@/components/welcome-overlay";
import type { CommonTranslations } from "@/lib/types";

interface LayoutProps {
	children: ReactNode;
	translations: CommonTranslations;
}

export default function Layout({ children, translations }: LayoutProps) {
	return (
		<div className="flex min-h-screen flex-col bg-background">
			<WalletSync />
			<WelcomeOverlay translations={translations.welcome_overlay} />
			<AppHeader translations={translations} />
			<main className="mx-auto w-full max-w-7xl flex-1 space-y-6 bg-background px-3 py-4 sm:space-y-8 sm:px-6 sm:py-8 lg:px-8">
				{children}
			</main>
			<AppFooter translations={translations.footer} />
		</div>
	);
}
