import { IconContext } from "@phosphor-icons/react";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import type { ReactNode } from "react";
import { WagmiProvider } from "wagmi";

import { ThemeProvider } from "@/components/theme-provider";
import { config } from "@/lib/wagmi/wagmi.config";

const ICON_CONTEXT = { className: "ph-icon", weight: "regular" } as const;

const queryClient = new QueryClient({
	defaultOptions: {
		queries: {
			refetchOnWindowFocus: false,
			retry: 1,
			// Default staleTime to reduce unnecessary refetches
			// Individual queries can override for more/less aggressive caching
			staleTime: 30_000, // 30 seconds default
			gcTime: 5 * 60_000, // 5 minutes garbage collection
		},
	},
});

export function Providers({ children }: { children: ReactNode }) {
	return (
		<IconContext.Provider value={ICON_CONTEXT}>
			<ThemeProvider>
				<WagmiProvider config={config}>
					<QueryClientProvider client={queryClient}>
						{children}
					</QueryClientProvider>
				</WagmiProvider>
			</ThemeProvider>
		</IconContext.Provider>
	);
}
