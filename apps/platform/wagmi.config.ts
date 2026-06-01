import { defineConfig } from "@wagmi/cli";
import { foundry, react } from "@wagmi/cli/plugins";

export default defineConfig({
	out: "app/frontend/wagmi.generated.ts",
	plugins: [
		foundry({
			project: "contracts/v1",
			include: ["Ern.json", "ERC20.json", "RewardsDistributor.json"],
		}),
		foundry({
			project: "contracts/v2",
			include: [
				"ErnVaultV2.json",
				"Provider.json",
				"AaveV3Provider.json",
				"HodlProvider.json",
			],
		}),
		react(),
	],
});
