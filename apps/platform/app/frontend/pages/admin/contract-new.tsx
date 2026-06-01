"use client";

import { Head, Link } from "@inertiajs/react";
import {
	ArrowLeft,
	ArrowSquareOut,
	CaretRight,
	CheckCircle,
	Rocket,
	ShieldCheckIcon,
	SpinnerGap,
	XCircle,
} from "@phosphor-icons/react";
import { type ReactNode, useEffect, useMemo, useRef, useState } from "react";
import {
	Button,
	Card,
	CardContent,
	CardHeader,
	CardTitle,
	Input,
	Label,
	Select,
	SelectContent,
	SelectItem,
	SelectTrigger,
	SelectValue,
} from "ui";
import {
	encodeDeployData,
	encodeFunctionData,
	getContractAddress,
	type Hash,
	type Hex,
	isAddress,
	keccak256,
	toBytes,
} from "viem";
import {
	useAccount,
	useChainId,
	usePublicClient,
	useWalletClient,
} from "wagmi";
import { TransactionFlowErrorBanner } from "@/components/admin/contract-manage/contract-write-form";
import { ConnectButton } from "@/components/connect-button";
import AdminLayout from "@/layouts/admin-layout";
import { getExplorerBaseUrl, getExplorerTxUrl } from "@/lib/explorer-urls";
import { apiFetch } from "@/lib/utils";
import { useNetworkCheck } from "@/onchain/hooks/use-network-check";
import { useTransactionFlow } from "@/onchain/hooks/use-transaction-flow";

function linkLibraries(
	bytecode: string,
	linkReferences: Array<{ source: string; name: string; offsets: number[] }>,
	libraryAddresses: Record<string, `0x${string}`>,
): Hex {
	let linked = bytecode.startsWith("0x") ? bytecode.slice(2) : bytecode;
	for (const ref of linkReferences) {
		const addr = libraryAddresses[ref.name];
		if (!addr) throw new Error(`Missing library address for ${ref.name}`);
		const addrHex = addr.slice(2).toLowerCase().padStart(40, "0");
		for (const offset of ref.offsets) {
			const charOffset = offset * 2;
			linked =
				linked.slice(0, charOffset) + addrHex + linked.slice(charOffset + 40);
		}
	}
	return `0x${linked}` as Hex;
}

interface ProviderMeta {
	provider_type: string;
	id: string;
}

interface DeploymentProgress {
	lib_addresses?: Record<string, string>;
	implementation_address?: string;
	proxy_address?: string;
	proxy_tx_hash?: string;
	provider_addresses?: string[];
	provider_metadata?: ProviderMeta[];
	initialized?: boolean;
}

interface Contract {
	id: number | null;
	name: string;
	address: string;
	underlying_asset: string;
	counterparty_asset: string;
	decimals: number;
	start_block: number;
	reward_duration: number | null;
	protocol_fee_bps: number | null;
	provider_allocations: Array<{
		provider_address: string;
		weight_bps: number;
		provider_type: string;
		protocol_address: string;
	}>;
	deployment_progress: DeploymentProgress | null;
}

type ProviderType = "aave_v3" | "spark" | "morpho_v2" | "hodl" | "mock";

const PROVIDER_TYPES: {
	value: ProviderType;
	label: string;
	needsProtocolAddress: boolean;
	protocolAddressLabel: string;
}[] = [
	{
		value: "aave_v3",
		label: "Aave V3",
		needsProtocolAddress: true,
		protocolAddressLabel: "Aave Pool Address",
	},
	{
		value: "spark",
		label: "Spark",
		needsProtocolAddress: true,
		protocolAddressLabel: "Spark Pool Address",
	},
	{
		value: "morpho_v2",
		label: "Morpho V2",
		needsProtocolAddress: true,
		protocolAddressLabel: "Morpho Vault Address",
	},
	{
		value: "hodl",
		label: "Hodl (no lending)",
		needsProtocolAddress: false,
		protocolAddressLabel: "",
	},
	{
		value: "mock",
		label: "Mock (testing)",
		needsProtocolAddress: false,
		protocolAddressLabel: "",
	},
];

const PROVIDER_ARTIFACT_KEY: Record<ProviderType, string> = {
	aave_v3: "aave_v3_provider",
	spark: "spark_provider",
	morpho_v2: "morpho_v2_provider",
	hodl: "hodl_provider",
	mock: "mock_provider",
};

interface ProviderInput {
	id: string;
	provider_type: ProviderType;
	protocol_address: string;
	allocation_bps: string;
}

interface OnChainConfig {
	reward_duration: string;
	protocol_fee_bps: string;
	fee_recipient: string;
	governance_timelock: string;
	providers: Array<{ address: string; allocation_bps: string }>;
	harvester_has_role: boolean;
	rebalancer_has_role: boolean;
}

interface DeploymentProgressStep {
	id: string;
	label: string;
	status: "pending" | "in_progress" | "done" | "error";
	details?: string;
}

const DEPLOYMENT_PROGRESS_TEMPLATE: DeploymentProgressStep[] = [
	{ id: "deploy-libs", label: "Deploy linked libraries", status: "pending" },
	{
		id: "deploy-implementation",
		label: "Deploy vault implementation",
		status: "pending",
	},
	{ id: "deploy-proxy", label: "Deploy vault proxy", status: "pending" },
	{ id: "deploy-providers", label: "Deploy providers", status: "pending" },
	{
		id: "simulate-initialize",
		label: "Simulate initialize preflight",
		status: "pending",
	},
	{
		id: "initialize-vault",
		label: "Initialize vault (providers + allocations)",
		status: "pending",
	},
	{ id: "finalize-db", label: "Finalize draft in database", status: "pending" },
	{ id: "readback", label: "Read on-chain configuration", status: "pending" },
];

function buildStepsFromProgress(
	p: DeploymentProgress | null,
): DeploymentProgressStep[] {
	const steps = DEPLOYMENT_PROGRESS_TEMPLATE.map((s) => ({ ...s }));
	if (!p) return steps;
	const mark = (id: string, done: boolean, details?: string) => {
		const found = steps.find((s) => s.id === id);
		if (found) {
			found.status = done ? "done" : "pending";
			if (done && details) found.details = `${details} (saved)`;
		}
	};
	const libAddrs = p.lib_addresses;
	const hasLibs = libAddrs != null && Object.keys(libAddrs).length > 0;
	mark(
		"deploy-libs",
		hasLibs,
		hasLibs
			? Object.entries(libAddrs)
					.map(([n, a]) => `${n}: ${a}`)
					.join(", ")
			: undefined,
	);
	mark(
		"deploy-implementation",
		!!p.implementation_address,
		p.implementation_address,
	);
	mark("deploy-proxy", !!p.proxy_address, p.proxy_address);
	const hasProviders =
		!!p.provider_addresses && p.provider_addresses.length > 0;
	mark(
		"deploy-providers",
		hasProviders,
		hasProviders
			? p.provider_addresses
					?.map((addr, i) => {
						const meta = p.provider_metadata?.[i];
						const label = meta
							? (PROVIDER_TYPES.find((t) => t.value === meta.provider_type)
									?.label ?? meta.provider_type)
							: undefined;
						return label ? `${label}: ${addr}` : addr;
					})
					.join(", ")
			: undefined,
	);
	mark("simulate-initialize", !!p.initialized);
	mark("initialize-vault", !!p.initialized);
	return steps;
}

interface PageProps {
	contract: Contract;
	underlying_assets: string[];
	deployment_artifacts: {
		ern_vault_v2: string;
		erc1967_proxy: string;
		hodl_provider: string;
		aave_v3_provider: string | null;
		spark_provider: string | null;
		erc4626_provider: string | null;
		morpho_v2_provider: string | null;
		mock_provider: string | null;
		vault_rebalance_lib: string;
		vault_emergency_lib: string;
		link_references: Array<{
			source: string;
			name: string;
			offsets: number[];
		}>;
		[key: string]: unknown;
	} | null;
	deployment_artifacts_error: string | null;
	default_harvester_address: string | null;
	default_swap_router_address: string | null;
	default_governance_timelock_address: string | null;
}

const vaultReadAbi = [
	{
		type: "function",
		name: "getProviders",
		stateMutability: "view",
		inputs: [],
		outputs: [{ name: "", type: "address[]" }],
	},
	{
		type: "function",
		name: "targetAllocation",
		stateMutability: "view",
		inputs: [{ name: "", type: "address" }],
		outputs: [{ name: "", type: "uint256" }],
	},
	{
		type: "function",
		name: "rewardDuration",
		stateMutability: "view",
		inputs: [],
		outputs: [{ name: "", type: "uint256" }],
	},
	{
		type: "function",
		name: "protocolFeeBps",
		stateMutability: "view",
		inputs: [],
		outputs: [{ name: "", type: "uint16" }],
	},
	{
		type: "function",
		name: "feeRecipient",
		stateMutability: "view",
		inputs: [],
		outputs: [{ name: "", type: "address" }],
	},
	{
		type: "function",
		name: "governanceTimelock",
		stateMutability: "view",
		inputs: [],
		outputs: [{ name: "", type: "address" }],
	},
	{
		type: "function",
		name: "hasRole",
		stateMutability: "view",
		inputs: [
			{ name: "role", type: "bytes32" },
			{ name: "account", type: "address" },
		],
		outputs: [{ name: "", type: "bool" }],
	},
] as const;

const erc20MetadataReadAbi = [
	{
		type: "function",
		name: "symbol",
		stateMutability: "view",
		inputs: [],
		outputs: [{ name: "", type: "string" }],
	},
	{
		type: "function",
		name: "decimals",
		stateMutability: "view",
		inputs: [],
		outputs: [{ name: "", type: "uint8" }],
	},
] as const;

const timelockReadAbi = [
	{
		type: "function",
		name: "getMinDelay",
		stateMutability: "view",
		inputs: [],
		outputs: [{ name: "", type: "uint256" }],
	},
] as const;

const extractErrorMessage = (error: unknown): string => {
	if (error instanceof Error) {
		const maybe = error as Error & {
			shortMessage?: string;
			details?: string;
			cause?: unknown;
		};
		if (maybe.shortMessage && maybe.shortMessage.trim().length > 0)
			return maybe.shortMessage;
		if (maybe.details && maybe.details.trim().length > 0) return maybe.details;
		if (
			maybe.cause &&
			maybe.cause instanceof Error &&
			maybe.cause.message.trim().length > 0
		) {
			return maybe.cause.message;
		}
		return maybe.message;
	}
	return String(error);
};

function AdminContractNew({
	contract,
	underlying_assets,
	deployment_artifacts,
	deployment_artifacts_error,
	default_harvester_address,
	default_swap_router_address,
	default_governance_timelock_address,
}: PageProps) {
	const syncWizardUrlWithDraftId = (id: number) => {
		if (typeof window === "undefined") return;
		const url = new URL(window.location.href);
		url.searchParams.set("contract_id", id.toString());
		window.history.replaceState(
			{},
			"",
			`${url.pathname}?${url.searchParams.toString()}`,
		);
	};

	const { isConnected, address: connectedAddress } = useAccount();
	const { data: walletClient } = useWalletClient();
	const publicClient = usePublicClient();
	const chainId = useChainId();
	const { isWrongNetwork, expectedChainName } = useNetworkCheck();
	const deploymentFlow = useTransactionFlow();

	const [savedDeploymentProgress, setSavedDeploymentProgress] =
		useState<DeploymentProgress | null>(contract.deployment_progress);
	const isDeployingRef = useRef(false);
	const lastPersistedProgressRef = useRef<DeploymentProgress | null>(null);
	const hasDeploymentProgress = savedDeploymentProgress != null;

	const initialStep = hasDeploymentProgress
		? 3
		: contract.provider_allocations.length > 0
			? 3
			: contract.id != null
				? 2
				: 1;
	const [step, setStep] = useState(initialStep);
	const [draftContractId, setDraftContractId] = useState<number | null>(
		contract.id,
	);
	const [stepError, setStepError] = useState<string | null>(null);
	const [isSavingStep1, setIsSavingStep1] = useState(false);
	const [isSavingStep2, setIsSavingStep2] = useState(false);
	const [isFinalizing, setIsFinalizing] = useState(false);
	const initialDeploymentSteps = buildStepsFromProgress(
		savedDeploymentProgress,
	);
	const [deploymentSteps, setDeploymentSteps] = useState<
		DeploymentProgressStep[]
	>(initialDeploymentSteps);
	const deploymentStepsRef = useRef<DeploymentProgressStep[]>(
		initialDeploymentSteps,
	);

	const [deploymentTxHash, setDeploymentTxHash] = useState("");
	const [deployedBy, setDeployedBy] = useState(connectedAddress || "");
	const [contractAddress, setContractAddress] = useState("");
	const [startBlock, setStartBlock] = useState("");
	const [onChainConfig, setOnChainConfig] = useState<OnChainConfig | null>(
		null,
	);

	const [underlyingAsset, setUnderlyingAsset] = useState(
		contract.underlying_asset,
	);
	const [counterpartyAsset] = useState(contract.counterparty_asset || "BTC");
	const [decimals] = useState(contract.decimals.toString());
	const [swapRouterAddress, setSwapRouterAddress] = useState(
		default_swap_router_address || "",
	);
	const [timelockAddress, setTimelockAddress] = useState(
		default_governance_timelock_address || "",
	);
	const [rewardTokenAsset, setRewardTokenAsset] = useState("WBTC");
	const [ownerAddress, setOwnerAddress] = useState(connectedAddress || "");
	const [harvesterAddress, setHarvesterAddress] = useState(
		default_harvester_address || connectedAddress || "",
	);
	const [feeRecipientAddress, setFeeRecipientAddress] = useState(
		connectedAddress || "",
	);
	const [rewardDuration, setRewardDuration] = useState(
		(contract.reward_duration ?? 604800).toString(),
	);
	const [protocolFeeBps, setProtocolFeeBps] = useState(
		(contract.protocol_fee_bps ?? 500).toString(),
	);
	const defaultVaultName = `Ern Vault V2 ${contract.underlying_asset} ${contract.counterparty_asset || "WBTC"}`;
	const defaultVaultSymbol = `ernV2-${contract.underlying_asset}-${contract.counterparty_asset || "WBTC"}`;
	const [vaultName, setVaultName] = useState(
		contract.name && !contract.name.startsWith("draft-")
			? contract.name
			: defaultVaultName,
	);
	const [vaultSymbol, setVaultSymbol] = useState(defaultVaultSymbol);

	const sortHodlLast = (list: ProviderInput[]) =>
		[...list].sort((a, b) => {
			if (a.provider_type === "hodl" && b.provider_type !== "hodl") return 1;
			if (a.provider_type !== "hodl" && b.provider_type === "hodl") return -1;
			return 0;
		});

	const [providers, setProvidersRaw] = useState<ProviderInput[]>(
		sortHodlLast(
			contract.provider_allocations.length > 0
				? contract.provider_allocations.map((allocation) => ({
						id: crypto.randomUUID(),
						provider_type: (allocation.provider_type || "hodl") as ProviderType,
						protocol_address: allocation.protocol_address || "",
						allocation_bps: allocation.weight_bps.toString(),
					}))
				: [
						{
							id: crypto.randomUUID(),
							provider_type: "hodl",
							protocol_address: "",
							allocation_bps: "10000",
						},
					],
		),
	);
	const setProviders: typeof setProvidersRaw = (action) =>
		setProvidersRaw((prev) => {
			const next = typeof action === "function" ? action(prev) : action;
			return sortHodlLast(next);
		});

	const underlyingAddressByAsset: Record<string, string> = {
		USDC: import.meta.env.VITE_USDC_ADDRESS || "",
		USDT: import.meta.env.VITE_USDT_ADDRESS || "",
	};
	const rewardTokenAddressByAsset: Record<string, string> = {
		WBTC: import.meta.env.VITE_WBTC_ADDRESS || "",
	};
	const underlyingTokenAddress =
		underlyingAddressByAsset[underlyingAsset] || "";
	const rewardTokenAddress = rewardTokenAddressByAsset[rewardTokenAsset] || "";

	useEffect(() => {
		if (!connectedAddress) return;
		setDeployedBy((current) =>
			current.trim().length > 0 ? current : connectedAddress,
		);
		setOwnerAddress((current) =>
			current.trim().length > 0 ? current : connectedAddress,
		);
		setHarvesterAddress((current) =>
			current.trim().length > 0 ? current : connectedAddress,
		);
		setFeeRecipientAddress((current) =>
			current.trim().length > 0 ? current : connectedAddress,
		);
	}, [connectedAddress]);

	useEffect(() => {
		if (draftContractId || typeof window === "undefined") return;
		const value = new URLSearchParams(window.location.search).get(
			"contract_id",
		);
		if (!value) return;
		const parsed = Number.parseInt(value, 10);
		if (Number.isFinite(parsed) && parsed > 0) {
			setDraftContractId(parsed);
		}
	}, [draftContractId]);

	const isAddressLike = (value: string) =>
		/^0x[a-fA-F0-9]{40}$/.test(value.trim());
	const explorerBaseUrl = getExplorerBaseUrl(chainId);
	const txExplorerUrl = deploymentTxHash
		? getExplorerTxUrl(deploymentTxHash as Hash, chainId)
		: null;
	const getAddressScannerUrl = (value: string): string | null => {
		if (!explorerBaseUrl || !isAddressLike(value)) return null;
		return `${explorerBaseUrl}/address/${value.trim()}`;
	};

	const step1BlockedReason = useMemo((): string | null => {
		if (!isAddress(underlyingTokenAddress))
			return "Underlying token address is invalid or missing.";
		if (!isAddress(rewardTokenAddress))
			return "Reward token address is invalid or missing.";
		if (!isAddress(swapRouterAddress))
			return "Swap router address is invalid or missing.";
		if (!isAddress(timelockAddress))
			return "Governance timelock address is invalid or missing.";
		if (!isAddress(feeRecipientAddress))
			return "Fee recipient address is invalid or missing.";
		if (!isAddress(ownerAddress)) return "Owner address is invalid or missing.";
		if (!isAddress(harvesterAddress))
			return "Harvester address is invalid or missing.";
		if (!vaultName.trim()) return "Vault name is required.";
		if (!vaultSymbol.trim()) return "Vault symbol is required.";
		const parsedRewardDuration = Number.parseInt(rewardDuration, 10);
		if (!Number.isFinite(parsedRewardDuration) || parsedRewardDuration <= 0)
			return "Reward duration must be a positive integer.";
		const parsedProtocolFeeBps = Number.parseInt(protocolFeeBps, 10);
		if (
			!Number.isFinite(parsedProtocolFeeBps) ||
			parsedProtocolFeeBps < 0 ||
			parsedProtocolFeeBps > 2000
		) {
			return "Protocol fee BPS must be between 0 and 2000.";
		}
		return null;
	}, [
		underlyingTokenAddress,
		rewardTokenAddress,
		swapRouterAddress,
		timelockAddress,
		feeRecipientAddress,
		ownerAddress,
		harvesterAddress,
		rewardDuration,
		protocolFeeBps,
		vaultName,
		vaultSymbol,
	]);

	const providersValidation = useMemo(() => {
		if (providers.length === 0) return "At least one provider is required.";
		let total = 0;
		for (let i = 0; i < providers.length; i++) {
			const provider = providers[i];
			const typeMeta = PROVIDER_TYPES.find(
				(t) => t.value === provider.provider_type,
			);
			if (!typeMeta) return `Provider ${i + 1} has unknown type.`;
			if (
				typeMeta.needsProtocolAddress &&
				!isAddress(provider.protocol_address)
			) {
				return `Provider ${i + 1} (${typeMeta.label}) requires a valid ${typeMeta.protocolAddressLabel}.`;
			}
			const parsed = Number.parseInt(provider.allocation_bps, 10);
			if (!Number.isFinite(parsed) || parsed < 0)
				return "Allocations must be non-negative integers.";
			total += parsed;
		}
		const lastProvider = providers[providers.length - 1];
		if (lastProvider.provider_type !== "hodl") {
			return "The last provider must be a HodlProvider.";
		}
		if (total !== 10_000)
			return `Provider allocations must sum to 10000 bps (current: ${total}).`;
		return null;
	}, [providers]);

	const deployBlockedReason = useMemo((): string | null => {
		if (!draftContractId) return "Complete Step 1 and Step 2 first.";
		if (providersValidation) return providersValidation;
		if (!isConnected || !connectedAddress)
			return "Connect your wallet to deploy.";
		if (isWrongNetwork) return `Switch to ${expectedChainName} to deploy.`;
		if (!walletClient)
			return "Wallet client unavailable. Reconnect your wallet.";
		if (!publicClient) return "RPC client unavailable. Refresh and try again.";
		if (!deployment_artifacts) return "Deployment artifacts are unavailable.";
		return null;
	}, [
		draftContractId,
		providersValidation,
		isConnected,
		connectedAddress,
		isWrongNetwork,
		expectedChainName,
		walletClient,
		publicClient,
		deployment_artifacts,
	]);

	const resolveCreatedAddress = async (
		txHash: Hash,
		label: string,
	): Promise<`0x${string}`> => {
		if (!publicClient)
			throw new Error("RPC client unavailable. Refresh and try again.");

		const receipt = await publicClient.waitForTransactionReceipt({
			hash: txHash,
		});
		if (receipt.status !== "success") {
			throw new Error(`${label} deployment transaction reverted (${txHash}).`);
		}
		if (receipt.contractAddress) return receipt.contractAddress;

		const tx = await publicClient.getTransaction({ hash: txHash });
		if (tx.to) {
			throw new Error(
				`${label} deployment tx is not a contract-creation tx (${txHash}).`,
			);
		}

		return getContractAddress({
			from: tx.from,
			nonce: BigInt(tx.nonce),
		});
	};

	const initializeDeploymentSteps = (
		fromProgress?: DeploymentProgress | null,
	) => {
		const steps = fromProgress
			? buildStepsFromProgress(fromProgress)
			: DEPLOYMENT_PROGRESS_TEMPLATE.map((s) => ({ ...s }));
		deploymentStepsRef.current = steps;
		setDeploymentSteps(steps);
	};

	const updateDeploymentStep = (
		id: string,
		status: DeploymentProgressStep["status"],
		details?: string,
	) => {
		const source =
			deploymentStepsRef.current.length > 0
				? deploymentStepsRef.current
				: DEPLOYMENT_PROGRESS_TEMPLATE;
		const next = source.map((step) =>
			step.id === id ? { ...step, status, details } : { ...step },
		);
		deploymentStepsRef.current = next;
		setDeploymentSteps(next);
	};

	const saveStep1 = async () => {
		if (step1BlockedReason) {
			setStepError(step1BlockedReason);
			return;
		}
		setStepError(null);
		setIsSavingStep1(true);
		try {
			if (draftContractId) {
				syncWizardUrlWithDraftId(draftContractId);
				const updateResponse = await apiFetch(
					`/admin/contracts/${draftContractId}/wizard/parameters`,
					{
						method: "PATCH",
						body: JSON.stringify({
							contract: {
								name: vaultName,
								underlying_asset: underlyingAsset,
								counterparty_asset: counterpartyAsset,
								decimals: Number.parseInt(decimals, 10),
								reward_duration: Number.parseInt(rewardDuration, 10),
								protocol_fee_bps: Number.parseInt(protocolFeeBps, 10),
							},
						}),
					},
				);
				const updateJson = (await updateResponse.json()) as {
					ok?: boolean;
					error?: string;
				};
				if (!updateResponse.ok || !updateJson.ok) {
					throw new Error(updateJson.error || "Failed to update step 1.");
				}
				setStep(2);
				return;
			}

			const response = await apiFetch("/admin/contracts/draft", {
				method: "POST",
				body: JSON.stringify({
					contract: {
						name: vaultName,
						underlying_asset: underlyingAsset,
						counterparty_asset: counterpartyAsset,
						decimals: Number.parseInt(decimals, 10),
						reward_duration: Number.parseInt(rewardDuration, 10),
						protocol_fee_bps: Number.parseInt(protocolFeeBps, 10),
					},
				}),
			});
			const json = (await response.json()) as {
				contract_id?: number;
				error?: string;
			};
			if (!response.ok || !json.contract_id) {
				throw new Error(json.error || "Failed to save step 1.");
			}
			setDraftContractId(json.contract_id);
			syncWizardUrlWithDraftId(json.contract_id);
			setStep(2);
		} catch (error) {
			setStepError(
				error instanceof Error ? error.message : "Failed to save step 1.",
			);
		} finally {
			setIsSavingStep1(false);
		}
	};

	const saveStep2 = async () => {
		if (!draftContractId) {
			setStepError("Step 1 must be completed first.");
			return;
		}
		if (providersValidation) {
			setStepError(providersValidation);
			return;
		}
		setStepError(null);
		setIsSavingStep2(true);
		try {
			const response = await apiFetch(
				`/admin/contracts/${draftContractId}/wizard/providers`,
				{
					method: "PATCH",
					body: JSON.stringify({
						providers: providers.map((provider) => ({
							address: "",
							allocation_bps: Number.parseInt(provider.allocation_bps, 10),
							provider_type: provider.provider_type,
							protocol_address: provider.protocol_address.trim().toLowerCase(),
						})),
					}),
				},
			);
			const json = (await response.json()) as { ok?: boolean; error?: string };
			if (!response.ok || !json.ok) {
				throw new Error(json.error || "Failed to save providers.");
			}
			setStep(3);
		} catch (error) {
			setStepError(
				error instanceof Error ? error.message : "Failed to save providers.",
			);
		} finally {
			setIsSavingStep2(false);
		}
	};

	const loadOnChainConfig = async (address: `0x${string}`) => {
		if (!publicClient) return;
		const providerAddresses = await publicClient.readContract({
			address,
			abi: vaultReadAbi,
			functionName: "getProviders",
		});
		const allocations = await Promise.all(
			providerAddresses.map(async (providerAddress) => {
				const allocation = await publicClient.readContract({
					address,
					abi: vaultReadAbi,
					functionName: "targetAllocation",
					args: [providerAddress],
				});
				return {
					address: providerAddress,
					allocation_bps: allocation.toString(),
				};
			}),
		);

		const [
			rewardDurationValue,
			protocolFeeValue,
			feeRecipientValue,
			timelockValue,
		] = await Promise.all([
			publicClient.readContract({
				address,
				abi: vaultReadAbi,
				functionName: "rewardDuration",
			}),
			publicClient.readContract({
				address,
				abi: vaultReadAbi,
				functionName: "protocolFeeBps",
			}),
			publicClient.readContract({
				address,
				abi: vaultReadAbi,
				functionName: "feeRecipient",
			}),
			publicClient.readContract({
				address,
				abi: vaultReadAbi,
				functionName: "governanceTimelock",
			}),
		]);

		const harvesterRole = keccak256(toBytes("HARVESTER_ROLE"));
		const rebalancerRole = keccak256(toBytes("ASSET_MANAGER_ROLE"));
		const [harvesterHasRole, rebalancerHasRole] = await Promise.all([
			publicClient.readContract({
				address,
				abi: vaultReadAbi,
				functionName: "hasRole",
				args: [harvesterRole, harvesterAddress as `0x${string}`],
			}),
			publicClient.readContract({
				address,
				abi: vaultReadAbi,
				functionName: "hasRole",
				args: [rebalancerRole, ownerAddress as `0x${string}`],
			}),
		]);

		setOnChainConfig({
			reward_duration: rewardDurationValue.toString(),
			protocol_fee_bps: protocolFeeValue.toString(),
			fee_recipient: feeRecipientValue,
			governance_timelock: timelockValue,
			providers: allocations,
			harvester_has_role: harvesterHasRole,
			rebalancer_has_role: rebalancerHasRole,
		});
	};

	const saveDeploymentProgressToServer = async (
		progress: DeploymentProgress,
	) => {
		if (!draftContractId) return;
		try {
			const res = await apiFetch(
				`/admin/contracts/${draftContractId}/wizard/deployment-progress`,
				{
					method: "PATCH",
					body: JSON.stringify({ deployment_progress: progress }),
				},
			);
			if (!res.ok) {
				const body = await res.json().catch(() => ({}));
				console.error("[deployment-progress] save failed:", res.status, body);
			} else if (isDeployingRef.current) {
				lastPersistedProgressRef.current = progress;
			} else {
				setSavedDeploymentProgress(progress);
			}
		} catch (err) {
			console.error("[deployment-progress] save error:", err);
		}
	};

	const resetDeploymentProgress = async () => {
		if (!draftContractId) return;
		await saveDeploymentProgressToServer({});
		setSavedDeploymentProgress(null);
		initializeDeploymentSteps();
		setStepError(null);
		deploymentFlow.reset();
	};

	const deployInStep3 = async () => {
		if (
			deployBlockedReason ||
			!deployment_artifacts ||
			!connectedAddress ||
			!walletClient ||
			!publicClient
		) {
			setStepError(deployBlockedReason || "Deployment is currently blocked.");
			return;
		}
		if (!draftContractId) {
			setStepError("Missing draft contract id.");
			return;
		}
		if (rewardTokenAddress.toLowerCase() === timelockAddress.toLowerCase()) {
			setStepError(
				"Reward token address and governance timelock address are the same. Use the WBTC token address for reward token.",
			);
			return;
		}

		try {
			await publicClient.readContract({
				address: underlyingTokenAddress as `0x${string}`,
				abi: erc20MetadataReadAbi,
				functionName: "symbol",
			});
			await publicClient.readContract({
				address: rewardTokenAddress as `0x${string}`,
				abi: erc20MetadataReadAbi,
				functionName: "symbol",
			});
		} catch {
			setStepError(
				"Underlying/reward token address is not an ERC20 metadata contract (symbol/decimals). Check token env addresses.",
			);
			return;
		}
		try {
			await publicClient.readContract({
				address: timelockAddress as `0x${string}`,
				abi: timelockReadAbi,
				functionName: "getMinDelay",
			});
		} catch {
			setStepError(
				`Governance timelock address is not a TimelockController-compatible contract: ${timelockAddress}`,
			);
			return;
		}

		for (const provider of providers) {
			const artifactKey = PROVIDER_ARTIFACT_KEY[provider.provider_type];
			const bytecode = deployment_artifacts[artifactKey] as string | null;
			if (!bytecode) {
				setStepError(
					`Deployment artifact for provider type "${provider.provider_type}" is not available. The contract may not be compiled.`,
				);
				return;
			}
		}

		setStepError(null);
		const saved = savedDeploymentProgress ?? {};
		isDeployingRef.current = true;
		lastPersistedProgressRef.current = null;
		setSavedDeploymentProgress(null);
		initializeDeploymentSteps(savedDeploymentProgress);
		let proxyHash: Hash | undefined = saved.proxy_tx_hash as Hash | undefined;
		let executionCompleted = false;

		await deploymentFlow.execute({}, async (): Promise<Hash[]> => {
			const hashes: Hash[] = [];
			const progress: DeploymentProgress = { ...saved };

			// --- Deploy libraries (skip if already done) ---
			const libAddresses: Record<string, `0x${string}`> = {};
			if (saved.lib_addresses && Object.keys(saved.lib_addresses).length > 0) {
				Object.assign(libAddresses, saved.lib_addresses);
				updateDeploymentStep(
					"deploy-libs",
					"done",
					Object.entries(libAddresses)
						.map(([n, a]) => `${n}: ${a} (resumed)`)
						.join(", "),
				);
			} else {
				updateDeploymentStep("deploy-libs", "in_progress");
				const libsToDeploy = [
					{
						name: "VaultEmergencyLib",
						bytecode: deployment_artifacts.vault_emergency_lib,
					},
					{
						name: "VaultRebalanceLib",
						bytecode: deployment_artifacts.vault_rebalance_lib,
					},
				];
				for (const lib of libsToDeploy) {
					const libHash = await walletClient.sendTransaction({
						account: connectedAddress,
						data: lib.bytecode as Hex,
					});
					hashes.push(libHash);
					const libAddr = await resolveCreatedAddress(libHash, lib.name);
					libAddresses[lib.name] = libAddr as `0x${string}`;
				}
				progress.lib_addresses = libAddresses;
				await saveDeploymentProgressToServer(progress);
				updateDeploymentStep(
					"deploy-libs",
					"done",
					Object.entries(libAddresses)
						.map(([n, a]) => `${n}: ${a}`)
						.join(", "),
				);
			}

			const linkedVaultBytecode = linkLibraries(
				deployment_artifacts.ern_vault_v2,
				deployment_artifacts.link_references,
				libAddresses,
			);

			// --- Deploy implementation (skip if already done) ---
			let implementationAddress: `0x${string}`;
			if (saved.implementation_address) {
				implementationAddress = saved.implementation_address as `0x${string}`;
				updateDeploymentStep(
					"deploy-implementation",
					"done",
					`${implementationAddress} (resumed)`,
				);
			} else {
				updateDeploymentStep("deploy-implementation", "in_progress");
				const implementationHash = await walletClient.sendTransaction({
					account: connectedAddress,
					data: linkedVaultBytecode,
				});
				hashes.push(implementationHash);
				implementationAddress = await resolveCreatedAddress(
					implementationHash,
					"Vault implementation",
				);
				progress.implementation_address = implementationAddress;
				await saveDeploymentProgressToServer(progress);
				updateDeploymentStep(
					"deploy-implementation",
					"done",
					implementationAddress,
				);
			}

			// --- Deploy proxy (skip if already done) ---
			let proxyAddress: `0x${string}`;
			if (saved.proxy_address && saved.proxy_tx_hash) {
				proxyAddress = saved.proxy_address as `0x${string}`;
				proxyHash = saved.proxy_tx_hash as Hash;
				updateDeploymentStep(
					"deploy-proxy",
					"done",
					`${proxyAddress} (resumed)`,
				);
			} else {
				updateDeploymentStep("deploy-proxy", "in_progress");
				const proxyDeployData = encodeDeployData({
					abi: [
						{
							type: "constructor",
							inputs: [
								{ name: "_logic", type: "address" },
								{ name: "_data", type: "bytes" },
							],
						},
					],
					bytecode: deployment_artifacts.erc1967_proxy as Hex,
					args: [implementationAddress, "0x"],
				});
				const createdProxyHash = await walletClient.sendTransaction({
					account: connectedAddress,
					data: proxyDeployData,
				});
				hashes.push(createdProxyHash);
				proxyHash = createdProxyHash;
				proxyAddress = await resolveCreatedAddress(
					createdProxyHash,
					"Vault proxy",
				);
				progress.proxy_address = proxyAddress;
				progress.proxy_tx_hash = createdProxyHash;
				await saveDeploymentProgressToServer(progress);
				updateDeploymentStep("deploy-proxy", "done", proxyAddress);
			}

			// --- Deploy providers (skip if already done and metadata matches) ---
			let deployedProviderAddresses: `0x${string}`[];
			const savedMetaMatches =
				saved.provider_addresses &&
				saved.provider_addresses.length === providers.length &&
				saved.provider_metadata &&
				saved.provider_metadata.length === providers.length &&
				saved.provider_metadata.every(
					(meta, i) =>
						meta.provider_type === providers[i].provider_type &&
						meta.id === providers[i].id,
				);
			if (savedMetaMatches && saved.provider_addresses) {
				deployedProviderAddresses = saved.provider_addresses as `0x${string}`[];
				updateDeploymentStep(
					"deploy-providers",
					"done",
					deployedProviderAddresses
						.map(
							(a, i) =>
								`${PROVIDER_TYPES.find((t) => t.value === providers[i].provider_type)?.label}: ${a} (resumed)`,
						)
						.join(", "),
				);
			} else {
				updateDeploymentStep("deploy-providers", "in_progress");
				deployedProviderAddresses = [];
				for (let i = 0; i < providers.length; i++) {
					const provider = providers[i];
					const typeMeta = PROVIDER_TYPES.find(
						(t) => t.value === provider.provider_type,
					);
					if (!typeMeta)
						throw new Error(`Unknown provider type: ${provider.provider_type}`);
					const artifactKey = PROVIDER_ARTIFACT_KEY[provider.provider_type];
					const providerBytecode = deployment_artifacts[artifactKey] as string;

					const constructorArgs: `0x${string}`[] = [
						proxyAddress,
						underlyingTokenAddress as `0x${string}`,
					];
					const constructorInputs = [
						{ name: "vault_", type: "address" },
						{ name: "asset_", type: "address" },
					];
					if (typeMeta.needsProtocolAddress) {
						constructorArgs.push(provider.protocol_address as `0x${string}`);
						constructorInputs.push({
							name:
								provider.provider_type === "aave_v3" ||
								provider.provider_type === "spark"
									? "pool_"
									: "externalVault_",
							type: "address",
						});
					}

					const providerDeployData = encodeDeployData({
						abi: [{ type: "constructor", inputs: constructorInputs }],
						bytecode: providerBytecode as Hex,
						args: constructorArgs,
					});
					const providerHash = await walletClient.sendTransaction({
						account: connectedAddress,
						data: providerDeployData,
					});
					hashes.push(providerHash);
					const providerAddr = await resolveCreatedAddress(
						providerHash,
						`Provider ${i + 1} (${typeMeta.label})`,
					);
					deployedProviderAddresses.push(providerAddr);
				}
				progress.provider_addresses = deployedProviderAddresses;
				progress.provider_metadata = providers.map((p) => ({
					provider_type: p.provider_type,
					id: p.id,
				}));
				await saveDeploymentProgressToServer(progress);
				updateDeploymentStep(
					"deploy-providers",
					"done",
					deployedProviderAddresses
						.map(
							(a, i) =>
								`${PROVIDER_TYPES.find((t) => t.value === providers[i].provider_type)?.label}: ${a}`,
						)
						.join(", "),
				);
			}

			// --- Initialize vault (skip if already done) ---
			if (saved.initialized) {
				updateDeploymentStep("simulate-initialize", "done", "(resumed)");
				updateDeploymentStep("initialize-vault", "done", "(resumed)");
			} else {
				const initializeAbi = [
					{
						type: "function" as const,
						name: "initialize",
						stateMutability: "nonpayable" as const,
						inputs: [
							{ name: "asset_", type: "address" },
							{ name: "rewardToken_", type: "address" },
							{ name: "swapRouter_", type: "address" },
							{ name: "providers_", type: "address[]" },
							{ name: "allocations_", type: "uint256[]" },
							{ name: "rewardDuration_", type: "uint256" },
							{ name: "protocolFeeBps_", type: "uint16" },
							{ name: "feeRecipient_", type: "address" },
							{ name: "owner_", type: "address" },
							{ name: "governanceTimelock_", type: "address" },
							{ name: "name_", type: "string" },
							{ name: "symbol_", type: "string" },
						],
						outputs: [],
					},
				];
				const initializeArgs = [
					underlyingTokenAddress as `0x${string}`,
					rewardTokenAddress as `0x${string}`,
					swapRouterAddress as `0x${string}`,
					deployedProviderAddresses,
					providers.map((provider) =>
						BigInt(Number.parseInt(provider.allocation_bps, 10)),
					),
					BigInt(Number.parseInt(rewardDuration, 10)),
					Number.parseInt(protocolFeeBps, 10),
					feeRecipientAddress as `0x${string}`,
					ownerAddress as `0x${string}`,
					timelockAddress as `0x${string}`,
					vaultName,
					vaultSymbol,
				] as const;

				const initializeData = encodeFunctionData({
					abi: initializeAbi,
					functionName: "initialize",
					args: initializeArgs,
				});

				updateDeploymentStep("simulate-initialize", "in_progress");
				try {
					await publicClient.simulateContract({
						account: connectedAddress,
						address: proxyAddress,
						abi: initializeAbi,
						functionName: "initialize",
						args: initializeArgs,
					});
					updateDeploymentStep("simulate-initialize", "done");
				} catch (error) {
					updateDeploymentStep(
						"simulate-initialize",
						"error",
						extractErrorMessage(error),
					);
					const details = extractErrorMessage(error);
					throw new Error(
						`Initialize preflight failed: ${details}. Params => asset=${underlyingTokenAddress}, rewardToken=${rewardTokenAddress}, router=${swapRouterAddress}, providers=[${deployedProviderAddresses.join(",")}], allocations=[${providers.map((p) => p.allocation_bps).join(",")}], rewardDuration=${rewardDuration}, protocolFeeBps=${protocolFeeBps}, feeRecipient=${feeRecipientAddress}, owner=${ownerAddress}, timelock=${timelockAddress}, name=${vaultName}, symbol=${vaultSymbol}`,
					);
				}
				updateDeploymentStep("initialize-vault", "in_progress");
				const initializeHash = await walletClient.sendTransaction({
					account: connectedAddress,
					to: proxyAddress,
					data: initializeData,
				});
				hashes.push(initializeHash);
				progress.initialized = true;
				await saveDeploymentProgressToServer(progress);
				updateDeploymentStep("initialize-vault", "done", initializeHash);
			}

			executionCompleted = true;
			return hashes;
		});

		if (!executionCompleted || !proxyHash) {
			isDeployingRef.current = false;
			const restorable =
				lastPersistedProgressRef.current ??
				(Object.keys(saved).length > 0 ? saved : null);
			if (restorable) {
				setSavedDeploymentProgress(restorable);
			}
			const current = deploymentStepsRef.current;
			const hasStale = current.some((s) => s.status === "in_progress");
			if (hasStale) {
				const cleaned = current.map((s) =>
					s.status === "in_progress" ? { ...s, status: "pending" as const } : s,
				);
				deploymentStepsRef.current = cleaned;
				setDeploymentSteps(cleaned);
			}
			return;
		}

		setIsFinalizing(true);
		try {
			const deployedAddress = await resolveCreatedAddress(
				proxyHash,
				"Vault proxy",
			);
			const receipt = await publicClient.getTransactionReceipt({
				hash: proxyHash,
			});
			if (receipt.status !== "success") {
				throw new Error("Proxy deployment transaction failed.");
			}

			updateDeploymentStep("finalize-db", "in_progress");
			const finalizeResponse = await apiFetch(
				`/admin/contracts/${draftContractId}/wizard/finalize`,
				{
					method: "PATCH",
					body: JSON.stringify({
						contract: {
							address: deployedAddress,
							start_block: receipt.blockNumber.toString(),
							deployment_tx_hash: proxyHash,
							deployed_by: connectedAddress,
						},
					}),
				},
			);
			const finalizeJson = (await finalizeResponse.json()) as {
				ok?: boolean;
				error?: string;
				warning?: string;
			};
			if (!finalizeResponse.ok || !finalizeJson.ok) {
				updateDeploymentStep(
					"finalize-db",
					"error",
					finalizeJson.error || "Failed to finalize deployment in DB.",
				);
				throw new Error(
					finalizeJson.error || "Failed to finalize deployment in DB.",
				);
			}
			updateDeploymentStep(
				"finalize-db",
				"done",
				finalizeJson.warning ? `Warning: ${finalizeJson.warning}` : undefined,
			);

			setDeploymentTxHash(proxyHash);
			setContractAddress(deployedAddress);
			setStartBlock(receipt.blockNumber.toString());
			setDeployedBy(connectedAddress);
			updateDeploymentStep("readback", "in_progress");
			await loadOnChainConfig(deployedAddress);
			updateDeploymentStep("readback", "done");
			setSavedDeploymentProgress(null);
			setStep(4);
		} catch (error) {
			const restorable =
				lastPersistedProgressRef.current ??
				(Object.keys(saved).length > 0 ? saved : null);
			if (restorable) {
				setSavedDeploymentProgress(restorable);
			}
			const next: DeploymentProgressStep[] = (
				deploymentStepsRef.current.length > 0
					? deploymentStepsRef.current
					: DEPLOYMENT_PROGRESS_TEMPLATE
			).map((step) =>
				step.status === "in_progress"
					? {
							...step,
							status: "error" as const,
							details: step.details || extractErrorMessage(error),
						}
					: step,
			);
			deploymentStepsRef.current = next;
			setDeploymentSteps(next);
			setStepError(
				error instanceof Error
					? error.message
					: "Failed to finalize deployment.",
			);
		} finally {
			isDeployingRef.current = false;
			setIsFinalizing(false);
		}
	};

	const step1Complete = !!draftContractId;
	const step2Complete = step > 2 || (step === 2 && !providersValidation);
	const deploymentCompleted = step === 4 && contractAddress.length > 0;

	return (
		<>
			<Head title="Admin - Deploy V2 Contract" />

			<div className="mb-4">
				<Link href="/admin/contracts">
					<Button
						variant="ghost"
						size="sm"
						className="gap-2"
						data-admin-allowed
					>
						<ArrowLeft className="size-4" />
						Back to Contracts
					</Button>
				</Link>
			</div>

			<Card className="max-w-4xl">
				<CardHeader>
					<CardTitle>Deploy V2 Contract Wizard</CardTitle>
				</CardHeader>
				<CardContent>
					<nav className="mb-8">
						<ol className="flex items-center">
							{[
								{ num: 1, label: "Parameters" },
								{ num: 2, label: "Providers" },
								{ num: 3, label: "Review + Deploy" },
								{ num: 4, label: "Done" },
							].map((s, i, arr) => {
								const isDone = step > s.num;
								const isCurrent = step === s.num;
								return (
									<li key={s.num} className="flex flex-1 items-center">
										<div className="flex flex-col items-center gap-1.5">
											<span
												className={`flex h-7 w-7 items-center justify-center rounded-full text-xs font-medium transition-colors ${
													isDone
														? "bg-success text-success-foreground"
														: isCurrent
															? "bg-foreground text-background ring-2 ring-foreground/20 ring-offset-2 ring-offset-background"
															: "bg-muted text-muted-foreground"
												}`}
											>
												{isDone ? <CheckCircle className="size-4" /> : s.num}
											</span>
											<span
												className={`text-center text-xs leading-tight ${
													isDone
														? "font-medium text-success"
														: isCurrent
															? "font-semibold text-foreground"
															: "text-muted-foreground"
												}`}
											>
												{s.label}
											</span>
										</div>
										{i < arr.length - 1 && (
											<div
												className={`mx-2 mb-5 h-px flex-1 transition-colors ${
													step > s.num ? "bg-success" : "bg-border"
												}`}
											/>
										)}
									</li>
								);
							})}
						</ol>
					</nav>

					{step === 1 && (
						<div className="space-y-4">
							<div className="rounded-md border border-border bg-muted/30 p-3 text-sm">
								<p className="font-medium">
									Step 1 stores deployment parameters in the database.
								</p>
								<p className="mt-1 text-muted-foreground">
									No deployment happens in this step.
								</p>
							</div>

							<div className="grid grid-cols-2 gap-4">
								<div className="space-y-2">
									<Label htmlFor="vault_name">Vault Name (ERC-20)</Label>
									<Input
										id="vault_name"
										type="text"
										value={vaultName}
										onChange={(e) => setVaultName(e.target.value)}
										placeholder="Ern Vault V2 USDC WBTC"
									/>
								</div>
								<div className="space-y-2">
									<Label htmlFor="vault_symbol">Vault Symbol (ERC-20)</Label>
									<Input
										id="vault_symbol"
										type="text"
										value={vaultSymbol}
										onChange={(e) => setVaultSymbol(e.target.value)}
										placeholder="ernV2-USDC-WBTC"
									/>
								</div>
							</div>

							<div className="grid grid-cols-2 gap-4">
								<div className="space-y-2">
									<Label htmlFor="underlying_asset_step1">
										Underlying Asset
									</Label>
									<Select
										value={underlyingAsset}
										onValueChange={(v) => v && setUnderlyingAsset(v)}
									>
										<SelectTrigger id="underlying_asset_step1">
											<SelectValue />
										</SelectTrigger>
										<SelectContent>
											{underlying_assets.map((asset) => (
												<SelectItem key={asset} value={asset}>
													{asset}
												</SelectItem>
											))}
										</SelectContent>
									</Select>
								</div>
								<div className="space-y-2">
									<Label htmlFor="underlying_address_step1">
										Underlying Token Address
									</Label>
									<Input
										id="underlying_address_step1"
										type="text"
										value={underlyingTokenAddress}
										readOnly
									/>
								</div>
							</div>

							<div className="grid grid-cols-2 gap-4">
								<div className="space-y-2">
									<Label htmlFor="reward_token_asset">Reward Token Asset</Label>
									<Select
										value={rewardTokenAsset}
										onValueChange={(v) => v && setRewardTokenAsset(v)}
									>
										<SelectTrigger id="reward_token_asset">
											<SelectValue />
										</SelectTrigger>
										<SelectContent>
											<SelectItem value="WBTC">WBTC</SelectItem>
										</SelectContent>
									</Select>
								</div>
								<div className="space-y-2">
									<Label htmlFor="reward_token_address">
										Reward Token Address
									</Label>
									<Input
										id="reward_token_address"
										type="text"
										value={rewardTokenAddress}
										readOnly
									/>
								</div>
							</div>

							<div className="grid grid-cols-2 gap-4">
								<div className="space-y-2">
									<Label htmlFor="swap_router_address">
										Swap Router Address
									</Label>
									<Input
										id="swap_router_address"
										type="text"
										value={swapRouterAddress}
										onChange={(e) => setSwapRouterAddress(e.target.value)}
										placeholder="0x..."
									/>
								</div>
								<div className="space-y-2">
									<Label htmlFor="timelock_address">Governance Timelock</Label>
									<Input
										id="timelock_address"
										type="text"
										value={timelockAddress}
										onChange={(e) => setTimelockAddress(e.target.value)}
										placeholder="0x..."
									/>
								</div>
							</div>

							<div className="grid grid-cols-2 gap-4">
								<div className="space-y-2">
									<Label htmlFor="fee_recipient_address">Fee Recipient</Label>
									<Input
										id="fee_recipient_address"
										type="text"
										value={feeRecipientAddress}
										onChange={(e) => setFeeRecipientAddress(e.target.value)}
										placeholder="0x..."
									/>
								</div>
								<div className="space-y-2">
									<Label htmlFor="owner_address">Owner (Admin Role)</Label>
									<Input
										id="owner_address"
										type="text"
										value={ownerAddress}
										onChange={(e) => setOwnerAddress(e.target.value)}
										placeholder="0x..."
									/>
								</div>
							</div>

							<div className="grid grid-cols-2 gap-4">
								<div className="space-y-2">
									<Label htmlFor="harvester_address">Harvester</Label>
									<Input
										id="harvester_address"
										type="text"
										value={harvesterAddress}
										onChange={(e) => setHarvesterAddress(e.target.value)}
										placeholder="0x..."
									/>
								</div>
								<div className="space-y-2">
									<Label htmlFor="protocol_fee_bps">Protocol Fee BPS</Label>
									<Input
										id="protocol_fee_bps"
										type="number"
										value={protocolFeeBps}
										onChange={(e) => setProtocolFeeBps(e.target.value)}
										min="0"
										max="2000"
									/>
								</div>
							</div>

							<div className="space-y-2">
								<Label htmlFor="reward_duration">
									Reward Duration (seconds)
								</Label>
								<Input
									id="reward_duration"
									type="number"
									value={rewardDuration}
									onChange={(e) => setRewardDuration(e.target.value)}
									min="1"
								/>
							</div>

							{step1BlockedReason ? (
								<p className="text-sm text-muted-foreground">
									{step1BlockedReason}
								</p>
							) : null}
							{stepError ? (
								<p className="text-sm text-destructive">{stepError}</p>
							) : null}

							<div className="flex gap-2">
								<Button
									variant="solid"
									colorScheme="primary"
									type="button"
									className="cursor-pointer gap-2"
									disabled={!!step1BlockedReason || isSavingStep1}
									onClick={saveStep1}
									size="sm"
								>
									{isSavingStep1 ? "Saving..." : "Next"}
									<CaretRight className="size-4" />
								</Button>
							</div>
						</div>
					)}

					{step === 2 && (
						<div className="space-y-4">
							<div className="rounded-md border border-border bg-muted/30 p-3 text-sm">
								<p className="font-medium">
									Step 2 configures provider types and allocations.
								</p>
								<p className="mt-1 text-muted-foreground">
									Providers will be deployed on-chain during Step 3. The last
									provider must be a HodlProvider.
								</p>
							</div>

							{providers.map((provider, index) => {
								const typeMeta = PROVIDER_TYPES.find(
									(t) => t.value === provider.provider_type,
								);
								return (
									<div
										key={provider.id}
										className="rounded-md border border-border p-3 space-y-3"
									>
										<div className="flex items-center justify-between">
											<span className="text-sm font-medium">
												Provider {index + 1}
											</span>
											<Button
												type="button"
												variant="soft"
												size="sm"
												className="cursor-pointer"
												disabled={providers.length <= 1}
												onClick={() =>
													setProviders((current) =>
														current.filter((row) => row.id !== provider.id),
													)
												}
											>
												Remove
											</Button>
										</div>
										<div className="grid grid-cols-2 gap-3">
											<div className="space-y-2">
												<Label htmlFor={`provider-type-${provider.id}`}>
													Type
												</Label>
												<Select
													value={provider.provider_type}
													onValueChange={(value) => {
														if (!value) return;
														setProviders((current) =>
															current.map((row) =>
																row.id === provider.id
																	? {
																			...row,
																			provider_type: value as ProviderType,
																			protocol_address: "",
																		}
																	: row,
															),
														);
													}}
												>
													<SelectTrigger id={`provider-type-${provider.id}`}>
														<SelectValue />
													</SelectTrigger>
													<SelectContent>
														{PROVIDER_TYPES.map((pt) => (
															<SelectItem key={pt.value} value={pt.value}>
																{pt.label}
															</SelectItem>
														))}
													</SelectContent>
												</Select>
											</div>
											<div className="space-y-2">
												<Label htmlFor={`provider-allocation-${provider.id}`}>
													Allocation (bps)
												</Label>
												<Input
													id={`provider-allocation-${provider.id}`}
													type="number"
													value={provider.allocation_bps}
													onChange={(e) =>
														setProviders((current) =>
															current.map((row) =>
																row.id === provider.id
																	? { ...row, allocation_bps: e.target.value }
																	: row,
															),
														)
													}
													min="0"
												/>
											</div>
										</div>
										{typeMeta?.needsProtocolAddress ? (
											<div className="space-y-2">
												<Label htmlFor={`provider-protocol-${provider.id}`}>
													{typeMeta.protocolAddressLabel}
												</Label>
												<Input
													id={`provider-protocol-${provider.id}`}
													type="text"
													value={provider.protocol_address}
													onChange={(e) =>
														setProviders((current) =>
															current.map((row) =>
																row.id === provider.id
																	? { ...row, protocol_address: e.target.value }
																	: row,
															),
														)
													}
													placeholder="0x..."
												/>
											</div>
										) : null}
									</div>
								);
							})}

							<div>
								<Button
									type="button"
									variant="soft"
									className="cursor-pointer"
									onClick={() =>
										setProviders((current) => [
											...current,
											{
												id: crypto.randomUUID(),
												provider_type: "hodl",
												protocol_address: "",
												allocation_bps: "0",
											},
										])
									}
								>
									Add Provider
								</Button>
							</div>

							{providersValidation ? (
								<p className="text-sm text-muted-foreground">
									{providersValidation}
								</p>
							) : null}
							{stepError ? (
								<p className="text-sm text-destructive">{stepError}</p>
							) : null}

							<div className="flex gap-2">
								<Button
									type="button"
									variant="soft"
									className="cursor-pointer"
									onClick={() => setStep(1)}
									size="sm"
								>
									Back
								</Button>
								<Button
									variant="solid"
									colorScheme="primary"
									type="button"
									className="cursor-pointer gap-2"
									disabled={!!providersValidation || isSavingStep2}
									onClick={saveStep2}
									size="sm"
								>
									{isSavingStep2 ? "Saving..." : "Next"}
									<CaretRight className="size-4" />
								</Button>
							</div>
						</div>
					)}

					{step === 3 && (
						<div className="space-y-4">
							{hasDeploymentProgress ? (
								<div className="rounded-md border border-amber-300 bg-amber-50 p-4 text-sm text-amber-900 flex items-center justify-between gap-4">
									<p className="font-medium">
										A previous deployment was interrupted. Click "Resume Deploy"
										to continue from where it left off, or start fresh.
									</p>
									<Button
										type="button"
										variant="outline"
										size="sm"
										className="cursor-pointer shrink-0 text-amber-900 border-amber-300 hover:bg-amber-100"
										onClick={resetDeploymentProgress}
									>
										Start Fresh
									</Button>
								</div>
							) : null}

							<div className="rounded-md border border-border p-4 text-sm">
								<div className="mb-2 flex items-center gap-2 font-medium">
									<ShieldCheckIcon className="size-4" />
									Review Before Deployment
								</div>
								<ul className="space-y-1 text-muted-foreground">
									<li>Draft contract id: {draftContractId}</li>
									<li>Underlying token: {underlyingTokenAddress}</li>
									<li>Reward token: {rewardTokenAddress}</li>
									<li>Swap router: {swapRouterAddress}</li>
									<li>Timelock: {timelockAddress}</li>
									<li>Fee recipient: {feeRecipientAddress}</li>
									<li>Owner: {ownerAddress}</li>
									<li>Harvester: {harvesterAddress}</li>
									<li>Vault name: {vaultName}</li>
									<li>Vault symbol: {vaultSymbol}</li>
									<li>Reward duration: {rewardDuration}</li>
									<li>Protocol fee bps: {protocolFeeBps}</li>
									<li>
										Providers:{" "}
										{providers
											.map((provider) => {
												const typeMeta = PROVIDER_TYPES.find(
													(t) => t.value === provider.provider_type,
												);
												const extra = typeMeta?.needsProtocolAddress
													? ` → ${provider.protocol_address}`
													: "";
												return `${typeMeta?.label || provider.provider_type}${extra} (${provider.allocation_bps} bps)`;
											})
											.join(", ")}
									</li>
								</ul>
							</div>

							{!isConnected ? (
								<ConnectButton label="Connect Wallet" />
							) : (
								<div className="rounded-md border border-border p-3 text-sm">
									<p>
										Connected wallet:{" "}
										<span className="font-mono text-xs">
											{connectedAddress}
										</span>
									</p>
									{isWrongNetwork ? (
										<p className="mt-1 text-destructive">
											Wrong network. Switch to {expectedChainName}.
										</p>
									) : null}
								</div>
							)}

							{!deployment_artifacts ? (
								<div className="space-y-1">
									<p className="text-sm text-destructive">
										Deployment artifacts are unavailable from `contracts/v2`.
									</p>
									{deployment_artifacts_error ? (
										<p className="whitespace-pre-wrap break-words text-xs text-destructive/90">
											{deployment_artifacts_error}
										</p>
									) : null}
								</div>
							) : null}

							{deployBlockedReason ? (
								<p className="text-sm text-muted-foreground">
									{deployBlockedReason}
								</p>
							) : null}
							{stepError ? (
								<p className="text-sm text-destructive">{stepError}</p>
							) : null}

							<div className="rounded-md border border-border p-3 text-sm">
								<p className="mb-2 font-medium">On-chain progress</p>
								<ul className="space-y-1.5">
									{deploymentSteps.map((progressStep) => (
										<li
											key={progressStep.id}
											className="flex items-center gap-2"
										>
											{progressStep.status === "done" ? (
												<CheckCircle className="size-4 shrink-0 text-success" />
											) : progressStep.status === "in_progress" ? (
												<SpinnerGap className="size-4 shrink-0 animate-spin text-foreground" />
											) : progressStep.status === "error" ? (
												<XCircle className="size-4 shrink-0 text-destructive" />
											) : (
												<span className="flex size-4 shrink-0 items-center justify-center">
													<span className="size-1.5 rounded-full bg-muted-foreground/40" />
												</span>
											)}
											<span
												className={
													progressStep.status === "done"
														? "text-success"
														: progressStep.status === "in_progress"
															? "text-foreground"
															: progressStep.status === "error"
																? "text-destructive"
																: "text-muted-foreground"
												}
											>
												{progressStep.label}
												{progressStep.details ? (
													<span className="text-muted-foreground">
														{" "}
														— {progressStep.details}
													</span>
												) : null}
											</span>
										</li>
									))}
								</ul>
							</div>

							<TransactionFlowErrorBanner
								flow={{
									isError: deploymentFlow.isError,
									errorKey: deploymentFlow.errorKey,
									state: deploymentFlow.state,
								}}
								isRetryable={deploymentFlow.isRetryable}
								onReset={deploymentFlow.reset}
							/>

							<div className="flex gap-2">
								<Button
									type="button"
									variant="soft"
									className="cursor-pointer"
									onClick={() => setStep(2)}
									size="sm"
								>
									Back
								</Button>
								<Button
									variant="solid"
									colorScheme="primary"
									type="button"
									className="cursor-pointer gap-2"
									disabled={
										!!deployBlockedReason ||
										deploymentFlow.isPending ||
										isFinalizing ||
										deploymentCompleted
									}
									onClick={deployInStep3}
									size="sm"
								>
									<Rocket className="size-4" />
									{deploymentFlow.isWaitingSignature
										? "Sign Deployment in Wallet..."
										: deploymentFlow.isConfirming || isFinalizing
											? "Deploying..."
											: hasDeploymentProgress
												? "Resume Deploy"
												: "Deploy Contract"}
								</Button>
							</div>
						</div>
					)}

					{step === 4 && (
						<div className="space-y-4">
							<div className="rounded-md border-success/20 bg-success/10 p-4 text-success-foreground">
								<div className="mb-2 flex items-center gap-2 font-medium">
									<CheckCircle className="size-4" />
									Deployment Successful
								</div>
								<p className="text-sm">
									The vault is deployed and saved in the database. It is created
									as inactive and hidden on frontend until manually activated.
								</p>
							</div>

							{deploymentSteps.length > 0 ? (
								<div className="rounded-md border border-border p-3 text-sm">
									<p className="mb-2 font-medium">On-chain progress</p>
									<ul className="space-y-1.5">
										{deploymentSteps.map((progressStep) => (
											<li
												key={progressStep.id}
												className="flex items-center gap-2"
											>
												{progressStep.status === "done" ? (
													<CheckCircle className="size-4 shrink-0 text-success" />
												) : progressStep.status === "in_progress" ? (
													<SpinnerGap className="size-4 shrink-0 animate-spin text-foreground" />
												) : progressStep.status === "error" ? (
													<XCircle className="size-4 shrink-0 text-destructive" />
												) : (
													<span className="flex size-4 shrink-0 items-center justify-center">
														<span className="size-1.5 rounded-full bg-muted-foreground/40" />
													</span>
												)}
												<span
													className={
														progressStep.status === "done"
															? "text-success"
															: progressStep.status === "in_progress"
																? "text-foreground"
																: progressStep.status === "error"
																	? "text-destructive"
																	: "text-muted-foreground"
													}
												>
													{progressStep.label}
													{progressStep.details ? (
														<span className="text-muted-foreground">
															{" "}
															— {progressStep.details}
														</span>
													) : null}
												</span>
											</li>
										))}
									</ul>
								</div>
							) : null}

							<div className="rounded-md border border-border p-4 text-sm">
								<div className="mb-2 font-medium">On-chain configuration</div>
								<ul className="space-y-1 text-muted-foreground">
									<li>Contract: {contractAddress}</li>
									<li>Deployment tx: {deploymentTxHash}</li>
									<li>Deployed by: {deployedBy}</li>
									<li>Start block: {startBlock}</li>
									<li>
										Reward duration:{" "}
										{onChainConfig?.reward_duration || rewardDuration}
									</li>
									<li>
										Protocol fee bps:{" "}
										{onChainConfig?.protocol_fee_bps || protocolFeeBps}
									</li>
									<li>
										Fee recipient:{" "}
										{onChainConfig?.fee_recipient || feeRecipientAddress}
									</li>
									<li>
										Timelock:{" "}
										{onChainConfig?.governance_timelock || timelockAddress}
									</li>
									<li>
										Providers:{" "}
										{(onChainConfig?.providers || []).map((provider) => (
											<span key={provider.address}>
												{provider.address} ({provider.allocation_bps} bps){" "}
											</span>
										))}
									</li>
								</ul>
							</div>

							<div className="rounded-md border-warning/20 bg-warning/10 p-3 text-sm text-warning-foreground">
								Configure role assignments on the contract view page before
								go-live. At minimum, configure harvester and rebalancer roles
								there.
							</div>

							<div className="flex flex-wrap gap-3">
								{txExplorerUrl ? (
									<a
										href={txExplorerUrl}
										target="_blank"
										rel="noopener noreferrer"
										className="inline-flex cursor-pointer items-center gap-1 text-sm hover:underline"
									>
										View deployment transaction
										<ArrowSquareOut className="size-3 shrink-0" />
									</a>
								) : null}
								{getAddressScannerUrl(contractAddress) ? (
									<a
										href={getAddressScannerUrl(contractAddress) as string}
										target="_blank"
										rel="noopener noreferrer"
										className="inline-flex cursor-pointer items-center gap-1 text-sm hover:underline"
									>
										View contract on scanner
										<ArrowSquareOut className="size-3 shrink-0" />
									</a>
								) : null}
							</div>

							{draftContractId ? (
								<Link href={`/admin/contracts/${draftContractId}`}>
									<Button
										variant="solid"
										colorScheme="primary"
										type="button"
										className="cursor-pointer"
										size="sm"
									>
										Go to Contract Page
									</Button>
								</Link>
							) : null}
						</div>
					)}

					{step >= 2 && step < 4 ? (
						<div className="mt-6 text-xs text-muted-foreground">
							Step 1 saved: {step1Complete ? "yes" : "no"} • Step 2 saved:{" "}
							{step2Complete ? "yes" : "no"}
						</div>
					) : null}
				</CardContent>
			</Card>
		</>
	);
}

AdminContractNew.layout = (page: ReactNode) => (
	<AdminLayout>{page}</AdminLayout>
);

export default AdminContractNew;
