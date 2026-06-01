import {
	ArrowDown,
	ArrowUp,
	Clock,
	Coins,
	CurrencyDollar,
	TrendUp,
	Users,
} from "@phosphor-icons/react";
import type { Meta, StoryObj } from "@storybook/react-vite";
import { Button } from "@ui/components/ui/button";
import { StatCard, StatCardGroup } from "@ui/components/ui/stat-card";
import { ToggleGroup, ToggleGroupItem } from "@ui/components/ui/toggle-group";
import { useState } from "react";

const meta = {
	title: "Components/Display/StatCard",
	component: StatCard,
	argTypes: {
		tone: {
			control: "select",
			options: ["default", "primary", "success"],
			description: "Colors the value text and icon",
		},
		loading: {
			control: "boolean",
			description: "Show skeleton loading state",
		},
	},
} satisfies Meta<typeof StatCard>;

export default meta;
type Story = StoryObj<typeof meta>;

// 1. Default
export const Default: Story = {
	args: {
		label: "Total Deposited",
		value: "$150,000",
		icon: CurrencyDollar,
	},
};

// 2. WithSecondary
export const WithSecondary: Story = {
	args: {
		label: "Claimable Rewards",
		value: "0.00036032",
		unit: "wBTC",
		secondary: "≈ $25.48",
		tone: "primary",
		icon: Coins,
	},
};

// 3. WithTooltip
export const WithTooltip: Story = {
	args: {
		label: "Earned",
		tooltip: "Total earnings since your first deposit",
		value: "0.00464142",
		unit: "wBTC",
		secondary: "≈ $328.27",
		tone: "success",
	},
};

// 4. Tones
export const Tones: Story = {
	args: { label: "Tones", value: "" },
	render: () => (
		<StatCardGroup columns={3}>
			<StatCard
				label="Default Tone"
				value="1,234.56"
				unit="USDC"
				secondary="≈ $1,234.56"
				icon={CurrencyDollar}
			/>
			<StatCard
				label="Primary Tone"
				value="0.00036032"
				unit="wBTC"
				secondary="≈ $25.48"
				tone="primary"
				icon={Coins}
			/>
			<StatCard
				label="Success Tone"
				value="0.00464142"
				unit="wBTC"
				secondary="≈ $328.27"
				tone="success"
				icon={TrendUp}
			/>
		</StatCardGroup>
	),
};

// 5. WithToken
export const WithToken: Story = {
	args: {
		label: "Total Earned",
		token: "btc",
		value: "0.00000000",
		unit: "wBTC",
		secondary: "≈ $0.00",
		tone: "primary",
	},
};

// 6. WithAction
export const WithAction: Story = {
	args: { label: "Claimable", value: "0.00030633" },
	render: () => (
		<div className="max-w-sm">
			<StatCard
				label="Claimable"
				value="0.00030633"
				unit="wBTC"
				secondary="≈ $21.67"
				tone="primary"
				icon={Coins}
				footer={
					<Button variant="solid" colorScheme="primary" size="sm">
						Claim
					</Button>
				}
			/>
		</div>
	),
};

// 7. WithFilter
export const WithFilter: Story = {
	args: { label: "Earned", value: "0.00262704" },
	render: () => {
		const [period, setPeriod] = useState(["30d"]);
		return (
			<div className="max-w-sm">
				<StatCard
					label="Earned"
					value="0.00262704"
					unit="wBTC"
					secondary="≈ $185.81"
					tone="success"
					footer={
						<ToggleGroup value={period} onValueChange={setPeriod} size="xs">
							<ToggleGroupItem value="7d">7d</ToggleGroupItem>
							<ToggleGroupItem value="30d">30d</ToggleGroupItem>
							<ToggleGroupItem value="all">All</ToggleGroupItem>
						</ToggleGroup>
					}
				/>
			</div>
		);
	},
};

// 8. WithTrend
export const WithTrend: Story = {
	args: {
		label: "Current APY",
		value: "4.52",
		unit: "%",
		secondary: "Blended rate",
		trend: { direction: "up", label: "+0.3%" },
		icon: TrendUp,
		tone: "success",
	},
};

// 9. Loading
export const Loading: Story = {
	args: {
		label: "Total Deposited",
		value: "",
		loading: true,
		secondary: "loading",
		icon: CurrencyDollar,
	},
};

// 10. Group
export const Group: Story = {
	args: { label: "Group", value: "" },
	render: () => (
		<StatCardGroup
			title="Your Position"
			action={
				<>
					<Button variant="solid" colorScheme="primary">
						<ArrowDown />
						Deposit
					</Button>
					<Button variant="soft">
						<ArrowUp />
						Withdraw
					</Button>
				</>
			}
		>
			<StatCard
				label="Deposited"
				value="75,000"
				unit="USDC"
				secondary="≈ $75,000.00"
				token="usdc"
			/>
			<StatCard
				label="Claimable"
				tooltip="Rewards available to claim now"
				value="0.00030633"
				unit="wBTC"
				secondary="≈ $21.67"
				tone="primary"
				icon={Coins}
				footer={
					<Button variant="solid" colorScheme="primary" size="sm">
						Claim
					</Button>
				}
			/>
			<StatCard
				label="Earned"
				tooltip="Total earnings for selected period"
				value="0.00262704"
				unit="wBTC"
				secondary="≈ $185.81"
				tone="success"
				icon={TrendUp}
			/>
		</StatCardGroup>
	),
};

// 11. PortfolioExample — shows period filter on earnings card (7d/30d/3m/lifetime)
export const PortfolioExample: Story = {
	args: { label: "Portfolio", value: "" },
	render: () => {
		const [earningsPeriod, setEarningsPeriod] = useState(["lifetime"]);
		return (
			<StatCardGroup title="Portfolio Overview" columns={3}>
				<StatCard
					label="Total Deposited"
					value="$150.0K"
					icon={CurrencyDollar}
					secondary="across 3 vaults"
				/>
				<StatCard
					label="Claimable Rewards"
					value="0.00036032"
					unit="wBTC"
					secondary="≈ $25.48"
					tone="primary"
					token="btc"
				/>
				<StatCard
					label="Earnings"
					value="0.00464142"
					unit="wBTC"
					secondary="≈ $328.27"
					tone="success"
					icon={Coins}
					footer={
						<ToggleGroup
							value={earningsPeriod}
							onValueChange={setEarningsPeriod}
							size="xs"
						>
							<ToggleGroupItem value="7d">7d</ToggleGroupItem>
							<ToggleGroupItem value="30d">30d</ToggleGroupItem>
							<ToggleGroupItem value="3m">3m</ToggleGroupItem>
							<ToggleGroupItem value="lifetime">All</ToggleGroupItem>
						</ToggleGroup>
					}
				/>
			</StatCardGroup>
		);
	},
};

// 12. VaultPositionExample
export const VaultPositionExample: Story = {
	args: { label: "Vault Position", value: "" },
	render: () => {
		const [earnedPeriod, setEarnedPeriod] = useState(["all"]);
		return (
			<StatCardGroup
				title="Your Position"
				action={
					<>
						<Button variant="solid" colorScheme="primary">
							<ArrowDown />
							Deposit
						</Button>
						<Button variant="soft">
							<ArrowUp />
							Withdraw
						</Button>
					</>
				}
				columns={3}
			>
				<StatCard label="Deposited" value="75,000" unit="USDC" token="usdc" />
				<StatCard
					label="Claimable"
					tooltip="Rewards available to claim now"
					value="0.00030633"
					unit="wBTC"
					secondary="≈ $21.67"
					tone="primary"
					icon={Coins}
					footer={
						<Button variant="solid" colorScheme="primary" size="sm">
							Claim
						</Button>
					}
				/>
				<StatCard
					label="Earned"
					tooltip="Total earnings for selected period"
					value="0.00262704"
					unit="wBTC"
					secondary="≈ $185.81"
					tone="success"
					footer={
						<ToggleGroup
							value={earnedPeriod}
							onValueChange={setEarnedPeriod}
							size="xs"
						>
							<ToggleGroupItem value="7d">7d</ToggleGroupItem>
							<ToggleGroupItem value="30d">30d</ToggleGroupItem>
							<ToggleGroupItem value="all">All</ToggleGroupItem>
						</ToggleGroup>
					}
				/>
			</StatCardGroup>
		);
	},
};

// 13. ReferralsExample
export const ReferralsExample: Story = {
	args: { label: "Referrals", value: "" },
	render: () => (
		<StatCardGroup title="Referral Stats" columns={4}>
			<StatCard
				label="Total Referrals"
				value="0"
				icon={Users}
				secondary="0 active"
			/>
			<StatCard
				label="Total Earned"
				value="0.00000000"
				unit="wBTC"
				secondary="≈ $0.00"
				tone="primary"
				token="btc"
			/>
			<StatCard
				label="Pending Rewards"
				value="0.00000000"
				unit="wBTC"
				secondary="≈ $0.00 next week"
				icon={Clock}
			/>
			<StatCard
				label="Reward Rate"
				value="10"
				unit="%"
				secondary="of referral yield for 1 year"
				tone="success"
				icon={TrendUp}
			/>
		</StatCardGroup>
	),
};
