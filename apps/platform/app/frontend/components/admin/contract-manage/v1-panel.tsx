import { Wallet } from "@phosphor-icons/react";
import { useCallback } from "react";
import { Alert, AlertDescription, AlertTitle } from "ui";
import type { Address } from "viem";
import { useAccount, useChainId, useChains, useReadContract } from "wagmi";
import { ContractReadCard } from "@/components/admin/contract-manage/contract-read-card";
import { ContractWriteForm } from "@/components/admin/contract-manage/contract-write-form";
import { ConnectButton } from "@/components/connect-button";
import { useNetworkCheck } from "@/onchain/hooks/use-network-check";
import type { ManageContract } from "@/pages/admin/contract-manage";
import { ernAbi, useWriteErn } from "@/wagmi.generated";

interface V1PanelProps {
	contract: ManageContract;
	walletConnected: boolean;
}

function formatUsd(value: unknown, decimals: number): string {
	if (value === undefined || value === null) return "-";
	try {
		const num = BigInt(value as string | number | bigint);
		const divisor = 10n ** BigInt(decimals);
		const integerPart = num / divisor;
		const fracPart = (((num < 0n ? -num : num) % divisor) * 100n) / divisor;

		const intStr = (integerPart < 0n ? -integerPart : integerPart)
			.toString()
			.replace(/\B(?=(\d{3})+(?!\d))/g, ",");
		const fracStr = fracPart.toString().padStart(2, "0");
		const sign = num < 0n ? "-" : "";

		return `$${sign}${intStr}.${fracStr}`;
	} catch {
		return String(value);
	}
}

function formatRaw(value: unknown): string {
	if (value === undefined || value === null) return "-";
	return String(BigInt(value as string | number | bigint));
}

function formatSeconds(value: unknown): string {
	if (value === undefined || value === null) return "-";
	try {
		const num = Number(BigInt(value as string | number | bigint));
		return `${num} sec`;
	} catch {
		return String(value);
	}
}

function formatBoolean(value: unknown): string {
	if (value === undefined || value === null) return "-";
	// canHarvest returns [bool, uint256]
	const arr = value as [boolean, bigint] | boolean;
	const bool = Array.isArray(arr) ? arr[0] : Boolean(value);
	return bool ? "Yes" : "No";
}

function formatDate(value: unknown): string {
	if (value === undefined || value === null) return "-";
	try {
		const num = Number(BigInt(value as string | number | bigint));
		const date = new Date(num * 1000);
		return date.toLocaleString();
	} catch {
		return String(value);
	}
}

function currentPlaceholder(value: unknown, example: string): string {
	if (value == null) return `null (ex: ${example})`;
	return String(value);
}

export function V1Panel({ contract, walletConnected }: V1PanelProps) {
	const address = contract.address as Address;
	const decimals = contract.decimals;
	const { writeContractAsync } = useWriteErn();
	const { address: walletAddress } = useAccount();
	const chainId = useChainId();
	const { isWrongNetwork, expectedChainName } = useNetworkCheck();
	const chains = useChains();
	const currentChain = chains.find((c) => c.id === chainId);

	const { data: harvestFeeData, refetch: refetchHarvestFee } = useReadContract({
		address,
		abi: ernAbi,
		functionName: "harvestFee",
		chainId,
	});
	const { data: withdrawFeeData, refetch: refetchWithdrawFee } =
		useReadContract({
			address,
			abi: ernAbi,
			functionName: "withdrawFee",
			chainId,
		});
	const { data: minYieldAmountData, refetch: refetchMinYieldAmount } =
		useReadContract({
			address,
			abi: ernAbi,
			functionName: "minYieldAmount",
			chainId,
		});
	const { data: harvestTimePeriodData, refetch: refetchHarvestTimePeriod } =
		useReadContract({
			address,
			abi: ernAbi,
			functionName: "harvestTimePeriod",
			chainId,
		});

	const refetchAll = useCallback(() => {
		refetchHarvestFee();
		refetchWithdrawFee();
		refetchMinYieldAmount();
		refetchHarvestTimePeriod();
	}, [
		refetchHarvestFee,
		refetchWithdrawFee,
		refetchMinYieldAmount,
		refetchHarvestTimePeriod,
	]);

	return (
		<div className="space-y-8">
			{/* Read-only section */}
			<section>
				<h2 className="mb-4 text-lg font-semibold">On-Chain Values</h2>
				<div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-3 xl:grid-cols-4">
					<ContractReadCard
						label="totalAssets"
						address={address}
						abi={ernAbi}
						functionName="totalAssets"
						chainId={chainId}
						formatValue={(v) => formatUsd(v, decimals)}
						tooltip="Total value of underlying assets held by the vault"
					/>
					<ContractReadCard
						label="totalSupply"
						address={address}
						abi={ernAbi}
						functionName="totalSupply"
						chainId={chainId}
						formatValue={(v) => formatUsd(v, decimals)}
						tooltip="Total vault shares currently in circulation"
					/>
					<ContractReadCard
						label="harvestFee"
						address={address}
						abi={ernAbi}
						functionName="harvestFee"
						chainId={chainId}
						formatValue={formatRaw}
						tooltip="Fee charged on each harvest operation (in wei)"
					/>
					<ContractReadCard
						label="withdrawFee"
						address={address}
						abi={ernAbi}
						functionName="withdrawFee"
						chainId={chainId}
						formatValue={formatRaw}
						tooltip="Fee charged on each withdrawal (in wei)"
					/>
					<ContractReadCard
						label="lockPeriod"
						address={address}
						abi={ernAbi}
						functionName="lockPeriod"
						chainId={chainId}
						formatValue={formatSeconds}
						tooltip="Minimum time deposits must remain locked before withdrawal"
					/>
					<ContractReadCard
						label="minYieldAmount"
						address={address}
						abi={ernAbi}
						functionName="minYieldAmount"
						chainId={chainId}
						formatValue={formatRaw}
						tooltip="Minimum yield threshold required to trigger a harvest (in wei)"
					/>
					<ContractReadCard
						label="harvestTimePeriod"
						address={address}
						abi={ernAbi}
						functionName="harvestTimePeriod"
						chainId={chainId}
						formatValue={formatSeconds}
						tooltip="Minimum time that must pass between consecutive harvests"
					/>
					<ContractReadCard
						label="cumulativeRewardPerShare"
						address={address}
						abi={ernAbi}
						functionName="cumulativeRewardPerShare"
						chainId={chainId}
						formatValue={formatRaw}
						tooltip="Accumulated reward per share used to calculate individual earnings"
					/>
					<ContractReadCard
						label="canHarvest"
						address={address}
						abi={ernAbi}
						functionName="canHarvest"
						chainId={chainId}
						formatValue={formatBoolean}
						tooltip="Whether a harvest can be executed right now (time + yield conditions met)"
					/>
					<ContractReadCard
						label="lastHarvest"
						address={address}
						abi={ernAbi}
						functionName="lastHarvest"
						chainId={chainId}
						formatValue={formatDate}
						tooltip="Timestamp of the most recent harvest"
					/>
				</div>
			</section>

			{!walletConnected ? (
				<Alert variant="warning">
					<Wallet className="size-4" />
					<AlertTitle>Wallet not connected</AlertTitle>
					<AlertDescription className="mt-2 space-y-3">
						<p>
							A connected wallet is required to sign admin transactions on this
							contract.
						</p>
						<ConnectButton label="Connect Wallet" />
					</AlertDescription>
				</Alert>
			) : (
				<>
					<Alert variant={isWrongNetwork ? "error" : "info"}>
						<Wallet className="size-4" />
						<AlertTitle>
							{isWrongNetwork ? "Wrong network" : "Wallet connected"}
						</AlertTitle>
						<AlertDescription>
							<span className="font-mono text-xs">{walletAddress}</span>
							{" on "}
							<span className="font-medium">
								{currentChain?.name ?? `Chain ${chainId}`}
							</span>
							{isWrongNetwork && (
								<span>
									{" "}
									— please switch to{" "}
									<span className="font-medium">{expectedChainName}</span>
								</span>
							)}
						</AlertDescription>
					</Alert>

					<section>
						<h2 className="mb-4 text-lg font-semibold">Admin Actions</h2>
						<div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-3">
							{/* Fee Management */}
							<ContractWriteForm
								title="Set Harvest Fee"
								fields={[
									{
										name: "fee",
										label: "Fee (wei)",
										type: "text",
										placeholder: currentPlaceholder(
											harvestFeeData,
											"5000000000000000",
										),
									},
								]}
								onSubmit={async (values) => {
									if (isWrongNetwork)
										throw new Error(
											`Wrong network — switch to ${expectedChainName}`,
										);
									if (!/^\d+$/.test(values.fee))
										throw new Error(
											"Fee must be a non-negative integer (digits only)",
										);
									const hash = await writeContractAsync({
										address,
										chainId,
										functionName: "setHarvestFee",
										args: [BigInt(values.fee)],
									});
									return hash;
								}}
								submitLabel="Set Harvest Fee"
								onSuccess={refetchAll}
							/>
							<ContractWriteForm
								title="Set Withdraw Fee"
								fields={[
									{
										name: "fee",
										label: "Fee (wei)",
										type: "text",
										placeholder: currentPlaceholder(
											withdrawFeeData,
											"3000000000000000",
										),
									},
								]}
								onSubmit={async (values) => {
									if (isWrongNetwork)
										throw new Error(
											`Wrong network — switch to ${expectedChainName}`,
										);
									if (!/^\d+$/.test(values.fee))
										throw new Error(
											"Fee must be a non-negative integer (digits only)",
										);
									const hash = await writeContractAsync({
										address,
										chainId,
										functionName: "setWithdrawFee",
										args: [BigInt(values.fee)],
									});
									return hash;
								}}
								submitLabel="Set Withdraw Fee"
								onSuccess={refetchAll}
							/>

							{/* Harvest Config */}
							<ContractWriteForm
								title="Set Min Yield Amount"
								fields={[
									{
										name: "amount",
										label: "Amount (wei)",
										type: "text",
										placeholder: currentPlaceholder(
											minYieldAmountData,
											"1000000000000000000",
										),
									},
								]}
								onSubmit={async (values) => {
									if (isWrongNetwork)
										throw new Error(
											`Wrong network — switch to ${expectedChainName}`,
										);
									if (!/^\d+$/.test(values.amount))
										throw new Error(
											"Amount must be a non-negative integer (digits only)",
										);
									const hash = await writeContractAsync({
										address,
										chainId,
										functionName: "setMinYieldAmount",
										args: [BigInt(values.amount)],
									});
									return hash;
								}}
								submitLabel="Set Min Yield"
								onSuccess={refetchAll}
							/>
							<ContractWriteForm
								title="Set Harvest Time Period"
								fields={[
									{
										name: "period",
										label: "Period (seconds)",
										type: "text",
										placeholder: currentPlaceholder(
											harvestTimePeriodData,
											"86400",
										),
									},
								]}
								onSubmit={async (values) => {
									if (isWrongNetwork)
										throw new Error(
											`Wrong network — switch to ${expectedChainName}`,
										);
									if (!/^\d+$/.test(values.period))
										throw new Error(
											"Period must be a non-negative integer (digits only)",
										);
									const hash = await writeContractAsync({
										address,
										chainId,
										functionName: "setHarvestTimePeriod",
										args: [BigInt(values.period)],
									});
									return hash;
								}}
								submitLabel="Set Time Period"
								onSuccess={refetchAll}
							/>

							{/* Harvester Management */}
							<ContractWriteForm
								title="Add Harvester"
								fields={[
									{
										name: "address",
										label: "Harvester Address",
										placeholder: "0xAbCdEf0123456789aBCdEf0123456789abCDef01",
									},
								]}
								onSubmit={async (values) => {
									if (isWrongNetwork)
										throw new Error(
											`Wrong network — switch to ${expectedChainName}`,
										);
									const hash = await writeContractAsync({
										address,
										chainId,
										functionName: "addHarvester",
										args: [values.address as Address],
									});
									return hash;
								}}
								submitLabel="Add Harvester"
								onSuccess={refetchAll}
							/>
							<ContractWriteForm
								title="Remove Harvester"
								fields={[
									{
										name: "address",
										label: "Harvester Address",
										placeholder: "0xAbCdEf0123456789aBCdEf0123456789abCDef01",
									},
								]}
								onSubmit={async (values) => {
									if (isWrongNetwork)
										throw new Error(
											`Wrong network — switch to ${expectedChainName}`,
										);
									const hash = await writeContractAsync({
										address,
										chainId,
										functionName: "removeHarvester",
										args: [values.address as Address],
									});
									return hash;
								}}
								submitLabel="Remove Harvester"
								onSuccess={refetchAll}
							/>
						</div>
					</section>
				</>
			)}
		</div>
	);
}
