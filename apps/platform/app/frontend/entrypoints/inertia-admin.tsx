import { createInertiaApp } from "@inertiajs/react";
import { PostHogProvider } from "posthog-js/react";
import type { ComponentType, ReactNode } from "react";
import { createRoot } from "react-dom/client";
import { Toaster } from "sonner";
import "@/stylesheets/application.css";
// Featurebase widget temporarily disabled.
// import { FeaturebaseWidget } from "@/components/featurebase-widget";
import { Providers } from "@/components/providers";
import { WalletProvider } from "@/components/wallet-context";

const appName = import.meta.env.VITE_APP_NAME || "App";
const posthogApiKey = import.meta.env.VITE_PUBLIC_POSTHOG_KEY;

// Admin entrypoint: loads all Inertia pages so admins can access both admin and public routes.
const pages = import.meta.glob("../pages/**/*.tsx");

createInertiaApp({
	title: (title) => `${title} - ${appName}`,
	resolve: async (name) => {
		const page = pages[`../pages/${name}.tsx`];
		if (!page) {
			throw new Error(`Page not found: ${name}`);
		}
		return (await page()) as {
			default: ComponentType<Record<string, unknown>> & {
				layout?: (page: ReactNode) => ReactNode;
			};
		};
	},
	setup({ el, App, props }) {
		const root = createRoot(el);
		const appTree = (
			<Providers>
				<WalletProvider>
					{/* Featurebase widget temporarily disabled. */}
					{/* {!window.location.pathname.startsWith("/admin") && <FeaturebaseWidget />} */}
					<Toaster
						position="top-right"
						toastOptions={{
							duration: 5000,
							classNames: {
								toast: "bg-card",
								title: "text-foreground",
								description: "text-muted-foreground",
								success: "bg-success/10 text-success-foreground",
								error: "bg-destructive/10 text-destructive",
							},
						}}
					/>
					<App {...props} />
				</WalletProvider>
			</Providers>
		);

		root.render(
			posthogApiKey ? (
				<PostHogProvider
					apiKey={posthogApiKey}
					options={{
						api_host: "https://d.ern.app",
						ui_host: "https://us.posthog.com",
						defaults: "2025-05-24",
						capture_exceptions: true,
						debug: import.meta.env.MODE === "development",
					}}
				>
					{appTree}
				</PostHogProvider>
			) : (
				appTree
			),
		);
	},
	progress: {
		color: "#E8612D",
	},
});
