import type { Meta, StoryObj } from "@storybook/react-vite";
import { VaultCard } from "@ui/components/ui/vault-card";

const meta = {
	title: "Components/Display/VaultCard",
	component: VaultCard,
	argTypes: {
		apy: { control: "number" },
		deprecated: { control: "boolean" },
		compact: { control: "boolean" },
	},
	args: {
		name: "ernUSDCV2",
		version: 2,
		sourceToken: "usdc",
		sourceLabel: "USDC",
		targetToken: "wbtc",
		targetLabel: "wBTC",
		apy: 2.06,
		apyLabel: "APY",
		tvl: "$120.0K",
		tvlLabel: "TVL",
		chain: "Ethereum",
		allocations: [{ name: "Aave", weight: 100 }],
		strategyLabel: "Strategy",
	},
} satisfies Meta<typeof VaultCard>;

export default meta;
type Story = StoryObj<typeof meta>;

// 1. Default — single USDC→wBTC V2 vault
export const Default: Story = {};

// 2. MultipleProviders — vault with diversified strategy
export const MultipleProviders: Story = {
	args: {
		name: "ernUSDCV3",
		version: 3,
		apy: 4.82,
		tvl: "$2.3M",
		allocations: [
			{ name: "Aave", weight: 55 },
			{ name: "Spark", weight: 30 },
			{ name: "Morpho", weight: 15 },
		],
	},
};

// 3. USDT variant
export const UsdtVault: Story = {
	args: {
		name: "ernUSDTV2",
		sourceToken: "usdt",
		sourceLabel: "USDT",
		apy: 2.01,
		tvl: "$120.0K",
	},
};

// 4. Deprecated — fully readable, muted background
export const Deprecated: Story = {
	args: {
		name: "ernUSDC",
		version: 1,
		apy: null,
		tvl: "$184.3K",
		deprecated: true,
	},
};

// 5. UnavailableAPY — null APY shows dash
export const UnavailableAPY: Story = {
	args: {
		name: "ernUSDCV2",
		apy: null,
		tvl: "$0",
	},
};

// 6. Compact — horizontal row layout
export const Compact: Story = {
	args: {
		compact: true,
	},
};

// 7. DeprecatedCompact — compact deprecated row
export const DeprecatedCompact: Story = {
	args: {
		name: "ernUSDC",
		version: 1,
		apy: null,
		tvl: "$184.3K",
		deprecated: true,
		compact: true,
	},
};

// 8. ComingSoon — upcoming vault with CTA slot
export const ComingSoon: Story = {
	args: {
		name: "ernBTCV1",
		version: 1,
		sourceToken: "btc",
		sourceLabel: "BTC",
		targetToken: "usdc",
		targetLabel: "USDC",
		apy: null,
		apyLabel: "",
		tvl: "",
		tvlLabel: "",
		comingSoon: true,
		allocations: [
			{ name: "Aave", weight: 60 },
			{ name: "Morpho", weight: 40 },
		],
		strategyLabel: "Strategy",
	},
};

// 9. Grid — cards in responsive grid layout
export const Grid: Story = {
	render: () => (
		<div className="grid grid-cols-[repeat(auto-fill,minmax(320px,1fr))] gap-4">
			<VaultCard
				name="ernUSDCV2"
				version={2}
				sourceToken="usdc"
				sourceLabel="USDC"
				targetToken="wbtc"
				targetLabel="wBTC"
				apy={2.06}
				apyLabel="APY"
				tvl="$120.0K"
				tvlLabel="TVL"
				chain="Ethereum"
				allocations={[{ name: "Aave", weight: 100 }]}
				strategyLabel="Strategy"
			/>
			<VaultCard
				name="ernUSDTV2"
				version={2}
				sourceToken="usdt"
				sourceLabel="USDT"
				targetToken="wbtc"
				targetLabel="wBTC"
				apy={2.01}
				apyLabel="APY"
				tvl="$120.0K"
				tvlLabel="TVL"
				chain="Ethereum"
				allocations={[{ name: "Aave", weight: 100 }]}
				strategyLabel="Strategy"
			/>
			<VaultCard
				name="ernUSDC"
				version={1}
				sourceToken="usdc"
				sourceLabel="USDC"
				targetToken="wbtc"
				targetLabel="wBTC"
				apy={null}
				apyLabel="APY"
				tvl="$184.3K"
				tvlLabel="TVL"
				chain="Ethereum"
				allocations={[{ name: "Aave", weight: 100 }]}
				deprecated
			/>
			<VaultCard
				name="ernUSDT"
				version={1}
				sourceToken="usdt"
				sourceLabel="USDT"
				targetToken="wbtc"
				targetLabel="wBTC"
				apy={null}
				apyLabel="APY"
				tvl="$127.9K"
				tvlLabel="TVL"
				chain="Ethereum"
				allocations={[{ name: "Aave", weight: 100 }]}
				deprecated
			/>
		</div>
	),
};
