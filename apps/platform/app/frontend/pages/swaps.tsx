import { Head, usePage } from "@inertiajs/react";
import { useCallback, useMemo, useState } from "react";
import { ToggleGroup, ToggleGroupItem } from "ui";
import Layout from "@/layouts/app-layout";
import type {
	CommonTranslations,
	RampPageTranslations,
	SharedProps,
} from "@/lib/types";
import type { BridgePageTranslations } from "@/pages/bridge";
import { BridgeContent } from "@/pages/bridge";
import { RampContent } from "@/pages/ramp";

interface SwapsPageTranslations {
	tab_buy_sell: string;
	tab_buy: string;
	tab_bridge: string;
}

interface SwapsTranslations extends CommonTranslations {
	page: {
		swaps: SwapsPageTranslations;
		buy_sell: RampPageTranslations;
		bridge: BridgePageTranslations;
	};
}

interface SwapsProps extends SharedProps {
	translations: SwapsTranslations;
	moonpay_api_key?: string;
}

type SwapTab = "buy_sell" | "bridge";

export default function SwapsPage() {
	const props = usePage<SwapsProps>().props;
	const { translations } = props;
	const t = translations.page.swaps;

	const buyEnabled = props.ramp_buy_enabled ?? true;
	const sellEnabled = props.ramp_sell_enabled ?? true;
	const buyOrSellEnabled = buyEnabled || sellEnabled;
	const bridgeEnabled = props.bridge_enabled ?? true;

	const availableTabs = useMemo(() => {
		const tabs: SwapTab[] = [];
		if (buyOrSellEnabled) tabs.push("buy_sell");
		if (bridgeEnabled) tabs.push("bridge");
		return tabs;
	}, [buyOrSellEnabled, bridgeEnabled]);

	const getInitialTab = useCallback((): SwapTab => {
		if (typeof window === "undefined") return availableTabs[0] ?? "buy_sell";
		const param = new URLSearchParams(window.location.search).get("tab");
		if (param && availableTabs.includes(param as SwapTab))
			return param as SwapTab;
		return availableTabs[0] ?? "buy_sell";
	}, [availableTabs]);

	const [activeTab, setActiveTab] = useState<SwapTab>(getInitialTab);

	const switchTab = useCallback((tab: SwapTab) => {
		setActiveTab(tab);
		const url = new URL(window.location.href);
		url.searchParams.set("tab", tab);
		if (tab === "bridge") {
			url.searchParams.delete("trade");
		}
		window.history.replaceState({}, "", url.toString());
	}, []);

	const showTabBar = availableTabs.length > 1;

	return (
		<Layout translations={translations}>
			<Head
				title={
					activeTab === "bridge"
						? t.tab_bridge
						: sellEnabled
							? t.tab_buy_sell
							: t.tab_buy
				}
			/>

			<div className="mx-auto w-full max-w-lg space-y-4">
				{showTabBar && (
					<ToggleGroup
						value={[activeTab]}
						onValueChange={(value) => {
							if (value.length > 0) switchTab(value[0] as SwapTab);
						}}
						className="w-full"
					>
						{buyOrSellEnabled && (
							<ToggleGroupItem value="buy_sell" className="flex-1">
								{sellEnabled ? t.tab_buy_sell : t.tab_buy}
							</ToggleGroupItem>
						)}
						{bridgeEnabled && (
							<ToggleGroupItem value="bridge" className="flex-1">
								{t.tab_bridge}
							</ToggleGroupItem>
						)}
					</ToggleGroup>
				)}

				{activeTab === "buy_sell" && buyOrSellEnabled ? (
					<RampContent pageTranslations={translations.page.buy_sell} />
				) : activeTab === "bridge" && bridgeEnabled ? (
					<BridgeContent pageTranslations={translations.page.bridge} />
				) : null}
			</div>
		</Layout>
	);
}
