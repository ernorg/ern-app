import { usePage } from "@inertiajs/react";
import {
	ArrowSquareOut,
	Info,
	SpinnerGap,
	Wallet,
} from "@phosphor-icons/react";
import {
	Network as BtcNetwork,
	validate as validateBtcAddress,
} from "bitcoin-address-validation";
import { useCallback, useEffect, useRef, useState } from "react";
import { toast } from "sonner";
import {
	Button,
	Card,
	CardContent,
	Checkbox,
	Eyebrow,
	Input,
	Text,
	ToggleGroup,
	ToggleGroupItem,
	Tooltip,
	TooltipPopup,
	TooltipTrigger,
} from "ui";
import { formatUnits, isAddress, parseUnits } from "viem";
import {
	useAccount,
	useChainId,
	useSendTransaction,
	useSwitchChain,
} from "wagmi";
import { ConnectButton } from "@/components/connect-button";
import type { CommonTranslations } from "@/lib/types";
import { apiFetch } from "@/lib/utils";
import {
	formatTokenAmount,
	useAddresses,
	useTokenBalance,
	useTransactionFlow,
} from "@/onchain";

export interface BridgePageTranslations {
	title: string;
	description: string;
	symbiosis_description: string;
	cex_title: string;
	cex_subtitle: string;
	cex_description: string;
	balance: string;
	insufficient_balance: string;
	max: string;
	asset_pair: string;
	chain_pair: string;
	btc_address_placeholder: string;
	invalid_btc_address: string;
	confirm_recipient: string;
	quotes: string;
	finding_best_rates: string;
	slippage_tolerance: string;
	slippage_auto: string;
	min_received: string;
	estimated_time: string;
	estimated_time_value: string;
	total_fee: string;
	connect_wallet_prompt: string;
	button_connect_wallet: string;
	button_preparing: string;
	button_enter_amount: string;
	button_enter_btc_address: string;
	button_confirm_recipient: string;
	button_insufficient_balance: string;
	button_loading_quote: string;
	button_continue_symbiosis: string;
	toast_connect_wallet: string;
	toast_wallet_not_ready: string;
	toast_invalid_btc_address: string;
	toast_invalid_amount: string;
	toast_finding_rates: string;
	toast_quote_not_ready: string;
	toast_switch_chain_failed: string;
	toast_bridge_success: string;
	toast_chain_not_configured: string;
	toast_bridge_failed: string;
}

interface BridgeTranslations extends CommonTranslations {
	page: BridgePageTranslations;
}

interface BridgeProps {
	translations: BridgeTranslations;
	[key: string]: unknown;
}

const BINANCE_LOGO_URL = "https://cdn.simpleicons.org/binance/F3BA2F";
const KRAKEN_LOGO_URL = "https://www.kraken.com/favicon.ico";
const SYMBIOSIS_LOGO_URL = "/images/symbiosis-logo.svg";
const BTC_LOGO_URL = "/images/token-btc.svg";
const WBTC_TO_BTC_LINKS = {
	binance: "https://www.binance.com/en/convert/WBTC/BTC",
	kraken: "https://www.kraken.com/convert/wbtc/btc",
} as const;
const SYMBIOSIS_ETHEREUM_CHAIN_ID = 1;
const SYMBIOSIS_BITCOIN_CHAIN_ID = 3652501241;
const ANVIL_CHAIN_ID = 31337;
const SYMBIOSIS_QUOTE_DEBOUNCE_MS = 700;
const SYMBIOSIS_QUOTE_TTL_MS = 30_000;
const SYMBIOSIS_BTC_ADDRESS = "0x1DfC1e32d75b3f4Cb2F2B1BCEcAD984E99eeba05";
function isValidBtcAddress(address: string): boolean {
	return validateBtcAddress(address, BtcNetwork.mainnet);
}
const SYMBIOSIS_PLACEHOLDER_BTC_ADDRESS =
	"bc1qw508d6qejxtdg4y5r3zarvary0c5xw7kv8f3t4";
const WBTC_DECIMALS = 8;
const SLIPPAGE_AUTO = "auto";
const SLIPPAGE_PRESETS = ["0.5", "1", "1.5", "2"];
const DEFAULT_SLIPPAGE = "2";

type SymbiosisTokenInfo = {
	amount?: string;
	decimals?: number;
	symbol?: string;
	priceUsd?: number;
};

type SymbiosisSwapResponse = {
	tx?: { chainId: number; to: string; data: string; value?: string };
	approveTo?: string;
	fee?: SymbiosisTokenInfo;
	fees?: Array<{
		provider?: string;
		value?: SymbiosisTokenInfo;
		description?: string;
	}>;
	tokenAmountOut?: SymbiosisTokenInfo;
	tokenAmountOutMin?: SymbiosisTokenInfo;
	estimatedTime?: number;
};

type BridgeQuote = {
	provider: string;
	status: number;
} & SymbiosisSwapResponse;

type BridgeQuotesResponse = {
	quotes: BridgeQuote[];
};

function normalizeDecimalSeparator(value: string): string {
	if (!value.includes(",")) return value;
	if (value.includes(".")) {
		const lastComma = value.lastIndexOf(",");
		const lastDot = value.lastIndexOf(".");
		if (lastComma > lastDot) {
			return value.replace(/\./g, "").replace(",", ".");
		}
		return value.replace(/,/g, "");
	}
	const lastComma = value.lastIndexOf(",");
	const afterComma = value.slice(lastComma + 1).replace(/\D/g, "");
	if (afterComma.length === 3) {
		return value.replace(/,/g, "");
	}
	return (
		value.slice(0, lastComma).replace(/,/g, "") +
		"." +
		value.slice(lastComma + 1)
	);
}

function formatAmountWithThousands(value: string) {
	const sanitized = normalizeDecimalSeparator(value).replace(/[^\d.]/g, "");
	if (sanitized === "") return "";

	const [rawInteger = "", ...rawDecimalParts] = sanitized.split(".");
	const integerDigits = rawInteger.replace(/^0+(?=\d)/, "");
	const integerForFormat = integerDigits === "" ? "0" : integerDigits;
	const formattedInteger = Number(integerForFormat).toLocaleString("en-US");
	const decimal = rawDecimalParts.join("");
	const cappedDecimal = decimal.slice(0, WBTC_DECIMALS);

	if (sanitized.includes(".") && cappedDecimal.length === 0) {
		return `${formattedInteger}.`;
	}

	if (cappedDecimal.length > 0) {
		return `${formattedInteger}.${cappedDecimal}`;
	}

	return formattedInteger;
}

function formatTokenAmountForInput(amount: bigint, decimals: number): string {
	const divisor = BigInt(10 ** decimals);
	const whole = amount / divisor;
	const remainder = amount % divisor;
	if (remainder === 0n) return whole.toString();
	const remainderStr = remainder.toString().padStart(decimals, "0");
	const trimmed = remainderStr.replace(/0+$/, "");
	return `${whole}.${trimmed}`;
}

export function BridgeContent({
	pageTranslations,
}: {
	pageTranslations?: BridgePageTranslations;
} = {}) {
	const { translations } = usePage<BridgeProps>().props;
	const page = pageTranslations ?? translations.page;
	const { isConnected, address } = useAccount();
	const chainId = useChainId();
	const { sendTransactionAsync } = useSendTransaction();
	const { switchChainAsync } = useSwitchChain();
	const { tokenAddresses } = useAddresses();
	const bridgeFlow = useTransactionFlow();
	const [isFindingBestRates, setIsFindingBestRates] = useState(false);
	const [symbiosisQuote, setSymbiosisQuote] =
		useState<SymbiosisSwapResponse | null>(null);
	const [symbiosisQuoteKey, setSymbiosisQuoteKey] = useState<string | null>(
		null,
	);
	const [symbiosisQuoteError, setSymbiosisQuoteError] = useState<string | null>(
		null,
	);
	const symbiosisQuoteFetchedAt = useRef<number>(0);
	const [amountInput, setAmountInput] = useState("");
	const [btcRecipientAddress, setBtcRecipientAddress] = useState("");
	const [isRecipientConfirmed, setIsRecipientConfirmed] = useState(false);
	// TODO: re-enable SLIPPAGE_AUTO as default when Symbiosis supports it
	const [slippage, setSlippage] = useState(DEFAULT_SLIPPAGE);
	const [customSlippage, setCustomSlippage] = useState("");
	const [isCustomSlippage, setIsCustomSlippage] = useState(false);
	const symbiosisSpender =
		symbiosisQuote?.approveTo && isAddress(symbiosisQuote.approveTo)
			? (symbiosisQuote.approveTo as `0x${string}`)
			: undefined;
	const wbtcBalance = useTokenBalance({
		tokenAddress: tokenAddresses.wbtc,
		spenderAddress: symbiosisSpender,
		enabled: isConnected && isAddress(tokenAddresses.wbtc),
	});

	const rawBalance = wbtcBalance.balance?.balance;

	const parsedAmount = Number.parseFloat(
		normalizeDecimalSeparator(amountInput).replace(/,/g, ""),
	);
	const hasValidAmount = Number.isFinite(parsedAmount) && parsedAmount > 0;

	const setAmountFromPercentage = useCallback(
		(pct: number) => {
			if (rawBalance == null) return;
			const raw = pct === 100 ? rawBalance : (rawBalance * BigInt(pct)) / 100n;
			setAmountInput(
				formatAmountWithThousands(
					formatTokenAmountForInput(raw, WBTC_DECIMALS),
				),
			);
		},
		[rawBalance],
	);

	const wbtcSwapAmount = amountInput.replace(/,/g, "");

	const getSymbiosisSwapRequestParams = useCallback(() => {
		if (!address) return null;
		const recipient = btcRecipientAddress.trim();
		const recipientForApi = isValidBtcAddress(recipient)
			? recipient
			: SYMBIOSIS_PLACEHOLDER_BTC_ADDRESS;

		try {
			const amountAtomic = parseUnits(wbtcSwapAmount, 8).toString();
			if (BigInt(amountAtomic) <= 0n) return null;

			const isAutoSlippage = slippage === SLIPPAGE_AUTO;
			const slippageBps = isAutoSlippage
				? null
				: Math.round(Number.parseFloat(slippage) * 100);
			const requestBody: Record<string, unknown> = {
				tokenAmountIn: {
					address: tokenAddresses.wbtc,
					amount: amountAtomic,
					chainId: SYMBIOSIS_ETHEREUM_CHAIN_ID,
					decimals: 8,
				},
				tokenOut: {
					chainId: SYMBIOSIS_BITCOIN_CHAIN_ID,
					address: SYMBIOSIS_BTC_ADDRESS,
					symbol: "BTC",
					decimals: 8,
				},
				from: address,
				to: recipientForApi,
			};
			if (slippageBps != null) {
				requestBody.slippage = slippageBps;
			}
			const key = `${address}:${recipientForApi}:${amountAtomic}:${slippageBps ?? "auto"}`;

			return { key, amountAtomic, requestBody };
		} catch {
			return null;
		}
	}, [
		address,
		btcRecipientAddress,
		wbtcSwapAmount,
		slippage,
		tokenAddresses.wbtc,
	]);

	useEffect(() => {
		if (!isConnected) {
			setSymbiosisQuote(null);
			setSymbiosisQuoteKey(null);
			setSymbiosisQuoteError(null);
			setIsFindingBestRates(false);
			return;
		}

		const params = getSymbiosisSwapRequestParams();
		if (!params) {
			setSymbiosisQuote(null);
			setSymbiosisQuoteKey(null);
			setSymbiosisQuoteError(null);
			setIsFindingBestRates(false);
			return;
		}

		let cancelled = false;
		const controller = new AbortController();

		setIsFindingBestRates(true);
		setSymbiosisQuoteError(null);

		const timeoutId = window.setTimeout(async () => {
			try {
				const response = await apiFetch("/api/bridge/quotes", {
					method: "POST",
					body: JSON.stringify(params.requestBody),
					signal: controller.signal,
				});
				if (!response.ok) {
					const errorBody = (await response.json().catch(() => null)) as {
						message?: string;
						errors?: string[];
					} | null;
					const parts = [
						errorBody?.message,
						...(errorBody?.errors ?? []),
					].filter(Boolean);
					const msg =
						parts.length > 0
							? parts.join("; ")
							: `Request failed (${response.status})`;
					throw new Error(msg);
				}

				const { quotes } = (await response.json()) as BridgeQuotesResponse;
				const symbiosis = quotes.find((q) => q.provider === "symbiosis");

				if (
					symbiosis &&
					symbiosis.status >= 200 &&
					symbiosis.status < 300 &&
					!cancelled
				) {
					setSymbiosisQuote(symbiosis);
					setSymbiosisQuoteKey(params.key);
					symbiosisQuoteFetchedAt.current = Date.now();
				} else {
					const msg =
						(symbiosis as Record<string, unknown>)?.message ??
						"Quote unavailable";
					throw new Error(String(msg));
				}
			} catch (error) {
				if (cancelled) return;
				setSymbiosisQuote(null);
				setSymbiosisQuoteKey(null);
				setSymbiosisQuoteError(
					error instanceof Error ? error.message : "Quote unavailable",
				);
			} finally {
				if (!cancelled) setIsFindingBestRates(false);
			}
		}, SYMBIOSIS_QUOTE_DEBOUNCE_MS);

		return () => {
			cancelled = true;
			controller.abort();
			window.clearTimeout(timeoutId);
		};
	}, [isConnected, getSymbiosisSwapRequestParams]);

	useEffect(() => {
		if (!symbiosisQuote) return;
		const remaining =
			SYMBIOSIS_QUOTE_TTL_MS - (Date.now() - symbiosisQuoteFetchedAt.current);
		if (remaining <= 0) {
			setSymbiosisQuote(null);
			setSymbiosisQuoteKey(null);
			symbiosisQuoteFetchedAt.current = 0;
			return;
		}
		const id = window.setTimeout(() => {
			setSymbiosisQuote(null);
			setSymbiosisQuoteKey(null);
			symbiosisQuoteFetchedAt.current = 0;
		}, remaining);
		return () => window.clearTimeout(id);
	}, [symbiosisQuote]);

	const executeBridge = useCallback(async () => {
		if (!isConnected || !address) {
			toast.error(page.toast_connect_wallet);
			return;
		}
		if (!sendTransactionAsync) {
			toast.error(page.toast_wallet_not_ready);
			return;
		}
		if (!isValidBtcAddress(btcRecipientAddress)) {
			toast.error(page.toast_invalid_btc_address);
			return;
		}

		const params = getSymbiosisSwapRequestParams();
		if (!params) {
			toast.error(page.toast_invalid_amount);
			return;
		}
		if (isFindingBestRates) {
			toast.error(page.toast_finding_rates);
			return;
		}
		if (!symbiosisQuote || symbiosisQuoteKey !== params.key) {
			toast.error(page.toast_quote_not_ready);
			return;
		}
		if (Date.now() - symbiosisQuoteFetchedAt.current > SYMBIOSIS_QUOTE_TTL_MS) {
			setSymbiosisQuote(null);
			setSymbiosisQuoteKey(null);
			symbiosisQuoteFetchedAt.current = 0;
			toast.error(page.toast_quote_not_ready);
			return;
		}

		const swap = symbiosisQuote;
		const tx = swap.tx;
		if (!tx?.to || !tx?.data || !tx?.chainId) {
			toast.error("Symbiosis response missing transaction payload.");
			return;
		}

		const useAnvilInDev = import.meta.env.DEV && chainId === ANVIL_CHAIN_ID;
		const executionChainId = useAnvilInDev ? ANVIL_CHAIN_ID : tx.chainId;

		if (chainId !== executionChainId) {
			try {
				await switchChainAsync({ chainId: executionChainId });
			} catch {
				toast.error(page.toast_switch_chain_failed);
				return;
			}
		}

		const needsApproval = swap.approveTo && isAddress(swap.approveTo);
		const currentAllowance = wbtcBalance.balance?.allowance ?? 0n;

		await bridgeFlow.execute(
			{
				tokenAddress: needsApproval ? tokenAddresses.wbtc : undefined,
				spenderAddress: needsApproval
					? (swap.approveTo as `0x${string}`)
					: undefined,
				currentAllowance: needsApproval ? currentAllowance : undefined,
				requiredAmount: needsApproval ? BigInt(params.amountAtomic) : undefined,
			},
			async () => {
				const hash = await sendTransactionAsync({
					chainId: executionChainId,
					to: tx.to as `0x${string}`,
					data: tx.data as `0x${string}`,
					value: BigInt(tx.value ?? "0"),
				});
				return hash;
			},
		);
	}, [
		address,
		bridgeFlow,
		btcRecipientAddress,
		chainId,
		getSymbiosisSwapRequestParams,
		isConnected,
		isFindingBestRates,
		sendTransactionAsync,
		symbiosisQuote,
		symbiosisQuoteKey,
		switchChainAsync,
		page,
		tokenAddresses.wbtc,
		wbtcBalance.balance?.allowance,
	]);

	useEffect(() => {
		if (bridgeFlow.isSuccess) {
			toast.success(page.toast_bridge_success);
			setAmountInput("");
			bridgeFlow.reset();
		}
	}, [bridgeFlow.isSuccess, page, bridgeFlow.reset]);

	useEffect(() => {
		if (bridgeFlow.isError && bridgeFlow.errorKey) {
			if (bridgeFlow.errorKey !== "user_rejected") {
				toast.error(page.toast_bridge_failed);
			}
		}
	}, [bridgeFlow.isError, bridgeFlow.errorKey, page]);

	const isBtcAddressValid = isValidBtcAddress(btcRecipientAddress.trim());
	const isWbtcBalanceInsufficient = (() => {
		if (!hasValidAmount || rawBalance == null) return false;
		try {
			const amount = parseUnits(wbtcSwapAmount, 8);
			return amount > rawBalance;
		} catch {
			return false;
		}
	})();

	const formattedWbtcBalance =
		rawBalance != null
			? formatTokenAmount(rawBalance, wbtcBalance.balance?.decimals ?? 8)
			: "--";

	const formatSymbiosisAmount = (token?: SymbiosisTokenInfo) => {
		if (!token?.amount) return "--";
		try {
			const formatted = formatTokenAmount(
				BigInt(token.amount),
				token.decimals ?? 8,
				8,
			);
			return `${formatted} ${token.symbol ?? ""}`.trim();
		} catch {
			return "--";
		}
	};

	const totalFeeUsd = (() => {
		const fees = symbiosisQuote?.fees;
		if (!fees || fees.length === 0) return null;
		let total = 0;
		for (const fee of fees) {
			const v = fee.value;
			if (!v?.amount || v.decimals === undefined || v.priceUsd === undefined)
				continue;
			const raw = parseFloat(formatUnits(BigInt(v.amount), v.decimals));
			total += raw * v.priceUsd;
		}
		return total > 0 ? total : null;
	})();

	const totalFeeText =
		totalFeeUsd != null
			? `$${totalFeeUsd.toLocaleString("en-US", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`
			: "--";

	const hasQuoteData =
		symbiosisQuote != null || isFindingBestRates || symbiosisQuoteError != null;

	const isBridgeDisabled =
		!isConnected ||
		bridgeFlow.isPending ||
		isFindingBestRates ||
		!hasValidAmount ||
		!isBtcAddressValid ||
		!isRecipientConfirmed ||
		isWbtcBalanceInsufficient ||
		!symbiosisQuote ||
		!symbiosisQuoteKey;

	return (
		<section className="mx-auto w-full max-w-lg space-y-6">
			<Card className="py-0">
				<CardContent className="space-y-8 p-6 sm:p-10">
					{/* ── You pay ── */}
					<div className="space-y-6">
						<Eyebrow as="h3" className="text-center">
							{page.asset_pair}
						</Eyebrow>

						{/* Hero amount — centered */}
						<div className="py-4">
							<Input
								type="text"
								inputMode="decimal"
								value={amountInput}
								onChange={(event) => {
									const raw = event.target.value
										.replace(/,/g, ".")
										.replace(/[^\d.]/g, "");
									const parts = raw.split(".");
									let sanitized =
										parts.length > 2
											? `${parts[0]}.${parts.slice(1).join("")}`
											: raw;
									if (sanitized.includes(".")) {
										const [int, dec] = sanitized.split(".");
										sanitized = `${int}.${dec.slice(0, WBTC_DECIMALS)}`;
									}
									setAmountInput(sanitized);
								}}
								placeholder="0 WBTC"
								disabled={bridgeFlow.isPending}
								variant="amount"
							/>

							<Text as="p" size="sm" className="mt-2 text-center tabular-nums">
								{page.balance.replace("%{amount}", formattedWbtcBalance)}
							</Text>
							{isWbtcBalanceInsufficient && (
								<Text
									as="p"
									size="sm"
									className="mt-1 text-center text-destructive"
								>
									{page.insufficient_balance}
								</Text>
							)}

							{/* Percentage toggles */}
							<div className="mx-auto mt-3 flex w-fit items-center gap-1">
								{[25, 50, 75].map((pct) => (
									<Button
										key={pct}
										variant="ghost"
										colorScheme="secondary"
										size="sm"
										disabled={rawBalance == null || bridgeFlow.isPending}
										onClick={() => setAmountFromPercentage(pct)}
									>
										{pct}%
									</Button>
								))}
								<Button
									variant="ghost"
									colorScheme="secondary"
									size="sm"
									disabled={rawBalance == null || bridgeFlow.isPending}
									onClick={() => setAmountFromPercentage(100)}
								>
									{page.max}
								</Button>
							</div>
						</div>

						{/* Slippage row — centered */}
						<div className="flex flex-wrap items-center justify-center gap-2">
							<Tooltip>
								<TooltipTrigger className="cursor-help text-muted-foreground">
									<Info className="size-3.5" />
								</TooltipTrigger>
								<TooltipPopup>{page.slippage_tolerance}</TooltipPopup>
							</Tooltip>
							<ToggleGroup
								value={[!isCustomSlippage ? slippage : "__custom__"]}
								onValueChange={(value) => {
									const val = value[0];
									if (val && val !== "__custom__") {
										setSlippage(val);
										setIsCustomSlippage(false);
										setCustomSlippage("");
									}
								}}
								size="xs"
							>
								{SLIPPAGE_PRESETS.map((pct) => (
									<ToggleGroupItem key={pct} value={pct}>
										{pct}%
									</ToggleGroupItem>
								))}
							</ToggleGroup>
							<Input
								nativeInput
								type="text"
								inputMode="decimal"
								placeholder="Custom"
								aria-label="Custom slippage percentage"
								value={isCustomSlippage ? customSlippage : ""}
								onChange={(e: React.ChangeEvent<HTMLInputElement>) => {
									const val = e.target.value.replace(/[^0-9.]/g, "");
									setCustomSlippage(val);
									setIsCustomSlippage(true);
									const parsed = Number.parseFloat(val);
									if (Number.isFinite(parsed) && parsed > 0 && parsed <= 100) {
										setSlippage(val);
									} else {
										setSlippage(DEFAULT_SLIPPAGE);
									}
								}}
								onBlur={() => {
									const parsed = Number.parseFloat(customSlippage);
									if (
										!customSlippage ||
										!Number.isFinite(parsed) ||
										parsed <= 0 ||
										parsed > 100
									) {
										setCustomSlippage("");
										setIsCustomSlippage(false);
										setSlippage(DEFAULT_SLIPPAGE);
									}
								}}
								onFocus={() => setIsCustomSlippage(true)}
								className="w-20"
							/>
						</div>
					</div>

					{/* ── You receive ── */}
					<div className="space-y-3">
						<Eyebrow as="h3">{page.chain_pair}</Eyebrow>
						<div className="rounded-2xl p-5 ring-1 ring-foreground/8">
							{/* BTC recipient address */}
							<div className="flex items-center gap-3">
								<img
									src={BTC_LOGO_URL}
									alt="btc"
									className="size-8 shrink-0 rounded-full"
									loading="lazy"
									width={32}
									height={32}
								/>
								<Input
									variant="ghost"
									placeholder={page.btc_address_placeholder}
									value={btcRecipientAddress}
									onChange={(event) => {
										setIsRecipientConfirmed(false);
										setBtcRecipientAddress(event.target.value.trim());
									}}
									disabled={bridgeFlow.isPending}
								/>
							</div>
							{!isBtcAddressValid && btcRecipientAddress && (
								<Text as="p" size="sm" className="mt-2 text-destructive">
									{page.invalid_btc_address}
								</Text>
							)}
						</div>
					</div>

					{/* Confirm checkbox */}
					{/* biome-ignore lint/a11y: label wraps checkbox for click-to-toggle */}
					<label className="flex cursor-pointer items-start gap-2">
						<Checkbox
							checked={isRecipientConfirmed}
							onCheckedChange={(checked) =>
								setIsRecipientConfirmed(checked as boolean)
							}
							disabled={bridgeFlow.isPending}
							className="mt-0.5"
						/>
						<Text as="span" size="sm">
							{page.confirm_recipient}
						</Text>
					</label>

					{/* Connect wallet prompt */}
					{!isConnected && hasValidAmount && (
						<div className="rounded-2xl p-4 text-center text-sm text-muted-foreground ring-1 ring-foreground/8">
							<div className="flex flex-col items-center gap-3">
								<div className="flex items-center gap-2">
									<Wallet className="size-4" />
									<span>{page.connect_wallet_prompt}</span>
								</div>
								<ConnectButton label={page.button_connect_wallet} />
							</div>
						</div>
					)}

					{/* ── Quote + CTA ── */}
					{hasQuoteData && (
						<div className="space-y-3">
							<Eyebrow as="h3">{page.quotes}</Eyebrow>

							{isFindingBestRates && (
								<div className="rounded-2xl p-4 text-sm text-muted-foreground ring-1 ring-foreground/8">
									<div className="flex items-center gap-2">
										<SpinnerGap className="size-4 animate-spin" />
										<span>{page.finding_best_rates}</span>
									</div>
								</div>
							)}

							{!isFindingBestRates &&
								(symbiosisQuote || symbiosisQuoteError) && (
									<div className="rounded-2xl p-4 ring-1 ring-foreground/8 space-y-4">
										<div className="flex items-center justify-between gap-3">
											<div className="flex items-center gap-2">
												<img
													src={SYMBIOSIS_LOGO_URL}
													alt="Symbiosis"
													className="h-7 w-7 rounded-full"
													loading="lazy"
													width={28}
													height={28}
												/>
												<Text as="span" size="sm">
													{page.symbiosis_description}
												</Text>
											</div>
											<span className="text-lg font-semibold tabular-nums">
												{symbiosisQuote
													? formatSymbiosisAmount(symbiosisQuote.tokenAmountOut)
													: "--"}
											</span>
										</div>

										{symbiosisQuoteError && (
											<Text as="p" size="sm" className="text-destructive">
												{symbiosisQuoteError}
											</Text>
										)}

										{symbiosisQuote && (
											<div className="space-y-1.5 text-xs text-muted-foreground">
												<div className="flex items-center justify-between">
													<span>{page.min_received}</span>
													<span>
														{formatSymbiosisAmount(
															symbiosisQuote.tokenAmountOutMin,
														)}
													</span>
												</div>
												{typeof symbiosisQuote.estimatedTime === "number" && (
													<div className="flex items-center justify-between">
														<span>{page.estimated_time}</span>
														<span>
															{page.estimated_time_value.replace(
																"%{minutes}",
																String(
																	Math.ceil(symbiosisQuote.estimatedTime / 60),
																),
															)}
														</span>
													</div>
												)}
												<div className="flex items-center justify-between">
													<span>{page.total_fee}</span>
													<span>{totalFeeText}</span>
												</div>
											</div>
										)}
									</div>
								)}

							{/* CTA */}
							<Button
								variant="solid"
								colorScheme="secondary"
								size="lg"
								className="w-full"
								onClick={executeBridge}
								disabled={isBridgeDisabled}
							>
								{bridgeFlow.isPending && (
									<SpinnerGap className="mr-2 size-4 animate-spin" />
								)}
								{!isConnected
									? page.button_connect_wallet
									: bridgeFlow.isPending
										? page.button_preparing
										: !hasValidAmount
											? page.button_enter_amount
											: !isBtcAddressValid
												? page.button_enter_btc_address
												: !isRecipientConfirmed
													? page.button_confirm_recipient
													: isWbtcBalanceInsufficient
														? page.button_insufficient_balance
														: isFindingBestRates
															? page.button_loading_quote
															: page.button_continue_symbiosis}
							</Button>
						</div>
					)}
				</CardContent>
			</Card>

			{/* CEX alternatives */}
			<Card className="py-0">
				<CardContent className="space-y-3 p-6 sm:p-10">
					<Eyebrow as="h3">{page.cex_title}</Eyebrow>
					<Text as="p" size="sm">
						{page.cex_subtitle}
					</Text>

					<a
						href={WBTC_TO_BTC_LINKS.binance}
						target="_blank"
						rel="noopener noreferrer"
						className="flex items-center justify-between rounded-2xl p-4 ring-1 ring-foreground/8 transition-all hover:ring-foreground/20"
					>
						<div className="flex items-center gap-2">
							<img
								src={BINANCE_LOGO_URL}
								alt="Binance"
								className="h-7 w-7 rounded-full object-contain"
								loading="lazy"
								width={28}
								height={28}
							/>
							<div>
								<span className="text-sm font-medium">Binance</span>
								<Eyebrow as="p" size="sm">
									{page.cex_description}
								</Eyebrow>
							</div>
						</div>
						<ArrowSquareOut className="size-4 text-muted-foreground" />
					</a>

					<a
						href={WBTC_TO_BTC_LINKS.kraken}
						target="_blank"
						rel="noopener noreferrer"
						className="flex items-center justify-between rounded-2xl p-4 ring-1 ring-foreground/8 transition-all hover:ring-foreground/20"
					>
						<div className="flex items-center gap-2">
							<img
								src={KRAKEN_LOGO_URL}
								alt="Kraken"
								className="h-7 w-7 rounded-full object-contain"
								loading="lazy"
								width={28}
								height={28}
							/>
							<div>
								<span className="text-sm font-medium">Kraken</span>
								<Eyebrow as="p" size="sm">
									{page.cex_description}
								</Eyebrow>
							</div>
						</div>
						<ArrowSquareOut className="size-4 text-muted-foreground" />
					</a>
				</CardContent>
			</Card>
		</section>
	);
}
