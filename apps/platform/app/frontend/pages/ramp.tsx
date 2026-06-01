import { usePage } from "@inertiajs/react";
import {
	Check,
	Clock,
	Copy,
	ShieldCheck,
	SpinnerGap,
} from "@phosphor-icons/react";
import { useCallback, useEffect, useRef, useState } from "react";
import { toast } from "sonner";
import {
	AlertDialog,
	AlertDialogCancel,
	AlertDialogContent,
	AlertDialogDescription,
	AlertDialogFooter,
	AlertDialogHeader,
	AlertDialogTitle,
	Badge,
	Button,
	Card,
	CardContent,
	Eyebrow,
	Input,
	Select,
	SelectItem,
	SelectPopup,
	SelectTrigger,
	Text,
	ToggleGroup,
	ToggleGroupItem,
} from "ui";
import { type Address, isAddress } from "viem";
import { useAccount, useWaitForTransactionReceipt } from "wagmi";
import { useWallet } from "@/components/wallet-context";
import type {
	RampPageTranslations,
	RampTranslations,
	SharedProps,
} from "@/lib/types";
import { apiFetch } from "@/lib/utils";
import { TOKEN_DECIMALS, tokenAddresses } from "@/onchain/addresses";
import { useNetworkCheck } from "@/onchain/hooks/use-network-check";
import { parseTokenAmount } from "@/onchain/types";
import { useWriteErc20Transfer } from "@/wagmi.generated";

type TradeType = "buy" | "sell";
type SupportedAsset = "USDC" | "USDT" | "wBTC";

const BUY_ASSETS: readonly SupportedAsset[] = ["USDC", "USDT"] as const;

interface DepositInstructions {
	provider: string;
	transactionId: string;
	baseCurrencyCode: string;
	baseCurrencyAmount: string;
	depositWalletAddress: string;
	depositWalletAddressTag?: string;
}

const FIAT_CURRENCIES = [
	"EUR",
	"USD",
	"GBP",
	"BRL",
	"MXN",
	"CAD",
	"CHF",
	"PLN",
	"SEK",
	"NOK",
	"DKK",
	"CZK",
	"HUF",
	"RON",
	"AUD",
];

const COUNTRY_TO_CURRENCY: Record<string, string> = {
	BR: "BRL",
	MX: "MXN",
	CA: "CAD",
	CH: "CHF",
	PL: "PLN",
	SE: "SEK",
	NO: "NOK",
	DK: "DKK",
	CZ: "CZK",
	HU: "HUF",
	RO: "RON",
	AU: "AUD",
};

function getCurrencyForCountry(countryCode: string): string {
	return COUNTRY_TO_CURRENCY[countryCode] ?? "EUR";
}

const FIAT_CURRENCY_SYMBOLS: Record<string, string> = {
	EUR: "€",
	USD: "$",
	GBP: "£",
	BRL: "R$",
	MXN: "$",
	CAD: "C$",
	CHF: "CHF",
	PLN: "zł",
	SEK: "kr",
	NOK: "kr",
	DKK: "kr",
	CZK: "Kč",
	HUF: "Ft",
	RON: "lei",
	AUD: "A$",
};

const FALLBACK_PAYMENT_METHODS: PaymentMethodOption[] = [
	{
		id: "card",
		name: "Debit or Credit Card",
		estimatedTime: "~5 min",
	},
	{
		id: "sepa",
		name: "SEPA Transfer",
		estimatedTime: "1-2 business days",
	},
];

const PAYMENT_METHOD_LOGOS: Record<string, string[]> = {
	card: [
		"/images/payment-visa.svg",
		"/images/payment-mastercard.svg",
		"/images/payment-apple-pay.svg",
	],
	sepa: ["/images/payment-sepa.svg"],
	bank_transfer: ["/images/payment-sepa.svg"],
	pix: [],
};

interface CountryOption {
	code: string;
	label: string;
}

interface PaymentMethodOption {
	id: string;
	name: string;
	estimatedTime: string;
}

interface BuyLimits {
	minBuyAmount: number | null;
	maxBuyAmount: number | null;
}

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

function formatDisplayAmount(input: string): string {
	if (input.trim() === "") return "0";
	if (input.includes(".")) {
		const [int, dec] = input.split(".");
		return `${Number(int || "0").toLocaleString("en-US")}.${dec}`;
	}
	return Number(input).toLocaleString("en-US");
}

function getCountryFromLocale(): string | null {
	const locale = navigator.languages?.[0] ?? navigator.language;
	if (!locale) return null;
	const parts = locale.split("-");
	const region =
		parts.length > 1 ? parts[parts.length - 1].toUpperCase() : null;
	return region && region.length === 2 ? region : null;
}

function shortenAddress(address: string) {
	if (address.length <= 12) return address;
	return `${address.slice(0, 6)}...${address.slice(-4)}`;
}

const SIZE_PX: Record<string, number> = {
	"size-4": 16,
	"size-5": 20,
	"size-6": 24,
	"size-8": 32,
	"size-10": 40,
};

function TokenLogo({
	asset,
	className = "size-8",
}: {
	asset: SupportedAsset;
	className?: string;
}) {
	const src =
		asset === "USDC"
			? "/images/token-usdc.svg"
			: asset === "USDT"
				? "/images/token-usdt.svg"
				: "/images/token-wbtc.svg";

	const sizeMatch = className.match(/size-(\d+)/);
	const px = sizeMatch ? (SIZE_PX[`size-${sizeMatch[1]}`] ?? 32) : 32;

	return (
		<img
			src={src}
			alt={asset}
			className={`rounded-full ${className}`}
			width={px}
			height={px}
		/>
	);
}

function PaymentLogos({ methodId }: { methodId: string }) {
	const logos = PAYMENT_METHOD_LOGOS[methodId] ?? [];
	if (logos.length === 0) return null;

	return (
		<div className="flex items-center gap-1.5">
			{logos.map((src) => (
				<span
					key={src}
					className="inline-flex h-7 w-10 items-center justify-center overflow-hidden rounded bg-muted/40"
				>
					<img
						src={src}
						alt=""
						className="h-full w-full object-contain"
						width={40}
						height={28}
					/>
				</span>
			))}
		</div>
	);
}

interface RampPageProps extends SharedProps {
	translations: RampTranslations;
	moonpay_api_key?: string;
	transak_api_key?: string;
}

interface QuoteProvider {
	id: string;
	name: string;
	logoSrc: string;
	href: string | null;
	amountIn: number;
	amountOut: number;
	amountOutInFiat: number;
	crypto: {
		symbol: string;
		name: string;
		address: string | null;
		decimals: number | null;
	};
	fiat: {
		symbol: string;
		name: string;
	};
	networkFee: number;
	paymentMethod: string;
	providerFee: number;
	receiver: {
		address: string | null;
	};
}

interface QuotesApiResponse {
	providers: Array<{
		id: string;
		name: string;
		logo_src: string;
		href: string | null;
		amount_in: number;
		amount_out: number;
		amount_out_in_fiat: number;
		crypto: {
			symbol: string;
			name: string;
			address: string | null;
			decimals: number | null;
		};
		fiat: {
			symbol: string;
			name: string;
		};
		network_fee: number;
		payment_method: string;
		provider_fee: number;
		receiver: {
			address: string | null;
		};
	}>;
}

export function RampContent({
	pageTranslations,
}: {
	pageTranslations?: RampPageTranslations;
} = {}) {
	const pageProps = usePage<RampPageProps>().props;
	const { translations, moonpay_api_key, current_locale } = pageProps;
	const t = pageTranslations ?? translations.page;
	const { wallet } = useWallet();

	const tradeType: TradeType = "buy";
	const [asset, setAsset] = useState<SupportedAsset>("USDC");
	const [amountInput, setAmountInput] = useState("");
	const [countryCode, setCountryCode] = useState(
		() => getCountryFromLocale() ?? "FR",
	);
	const [fiatCurrency, setFiatCurrency] = useState(() =>
		getCurrencyForCountry(getCountryFromLocale() ?? "FR"),
	);
	const [paymentMethod, setPaymentMethod] = useState("card");
	const [paymentMethods, setPaymentMethods] = useState<PaymentMethodOption[]>(
		FALLBACK_PAYMENT_METHODS,
	);
	const [selectedProviderId, setSelectedProviderId] = useState<string | null>(
		null,
	);
	const [quoteProviders, setQuoteProviders] = useState<QuoteProvider[]>([]);
	const [isQuotesLoading, setIsQuotesLoading] = useState(false);
	const [quotesError, setQuotesError] = useState<string | null>(null);
	const [limits, setLimits] = useState<BuyLimits>({
		minBuyAmount: null,
		maxBuyAmount: null,
	});
	const [isIdVerified, setIsIdVerified] = useState(false);
	const [redirectingProvider, setRedirectingProvider] =
		useState<QuoteProvider | null>(null);
	const [isCheckoutLoading, setIsCheckoutLoading] = useState(false);
	const redirectTimerRef = useRef<ReturnType<typeof setTimeout> | null>(null);
	const cancelledRef = useRef(false);
	const amountInputRef = useRef<HTMLInputElement>(null);
	const [depositInstructions, setDepositInstructions] =
		useState<DepositInstructions | null>(null);
	const [depositCopied, setDepositCopied] = useState(false);
	const depositCopiedTimeoutRef = useRef<ReturnType<typeof setTimeout> | null>(
		null,
	);

	const { isConnected: isWagmiConnected } = useAccount();
	const { isWrongNetwork, switchToCorrectNetwork, expectedChainName } =
		useNetworkCheck();
	const erc20Transfer = useWriteErc20Transfer();
	const { isLoading: isDepositConfirming, isSuccess: isDepositConfirmed } =
		useWaitForTransactionReceipt({ hash: erc20Transfer.data });

	// biome-ignore lint/correctness/useExhaustiveDependencies: fire once on deposit confirmation
	useEffect(() => {
		if (isDepositConfirmed && depositInstructions) {
			const toastOptions: Parameters<typeof toast.success>[1] = {
				description: t.toast.transaction_processing,
				duration: 15_000,
			};

			if (depositInstructions.provider === "moonpay" && moonpay_api_key) {
				toastOptions.action = {
					label: t.toast.track_on_moonpay,
					onClick: () =>
						window.open(
							`https://sell.moonpay.com/transaction_receipt?transactionId=${depositInstructions.transactionId}&apiKey=${moonpay_api_key}`,
							"_blank",
						),
				};
			} else if (depositInstructions.provider === "transak") {
				toastOptions.description = t.toast.transak_order_tracking;
			}

			toast.success(t.toast.transaction_submitted, toastOptions);
			setDepositInstructions(null);
			erc20Transfer.reset();
		}
	}, [isDepositConfirmed]);

	useEffect(() => {
		return () => {
			if (depositCopiedTimeoutRef.current) {
				clearTimeout(depositCopiedTimeoutRef.current);
			}
		};
	}, []);

	useEffect(() => {
		const params = new URLSearchParams(window.location.search);

		const moonpayTxId = params.get("transactionId");
		const transakOrderId = params.get("orderId");
		const provider = transakOrderId ? "transak" : "moonpay";
		const transactionId = provider === "transak" ? transakOrderId : moonpayTxId;

		if (!transactionId) return;

		const clearRedirectParams = () => {
			const cleanUrl = new URL(window.location.href);
			for (const key of [
				"transactionId",
				"transactionStatus",
				"baseCurrencyCode",
				"baseCurrencyAmount",
				"depositWalletAddress",
				"depositWalletAddressTag",
				"orderId",
				"status",
				"fiatCurrency",
				"cryptoCurrency",
				"fiatAmount",
				"cryptoAmount",
				"isBuyOrSell",
				"walletAddress",
				"totalFeeInFiat",
				"partnerCustomerId",
				"partnerOrderId",
				"network",
			]) {
				cleanUrl.searchParams.delete(key);
			}
			window.history.replaceState({}, "", cleanUrl.toString());
		};

		const hasDepositWallet = params.has("depositWalletAddress");

		if (hasDepositWallet && provider === "moonpay") {
			apiFetch("/api/ramps/verify_transaction", {
				method: "POST",
				headers: { "Content-Type": "application/json" },
				body: JSON.stringify({ provider, transactionId }),
			})
				.then((res) => {
					if (!res.ok) throw new Error("verification failed");
					return res.json();
				})
				.then(
					(data: {
						transactionId: string;
						baseCurrencyCode: string;
						baseCurrencyAmount: string;
						depositWalletAddress: string;
						depositWalletAddressTag?: string;
					}) => {
						setDepositInstructions({
							provider: "moonpay",
							transactionId: data.transactionId,
							baseCurrencyCode: data.baseCurrencyCode,
							baseCurrencyAmount: data.baseCurrencyAmount,
							depositWalletAddress: data.depositWalletAddress,
							depositWalletAddressTag: data.depositWalletAddressTag,
						});
						clearRedirectParams();
					},
				)
				.catch(() => {
					clearRedirectParams();
					toast.error(t.toast.verification_failed);
				});
		} else if (provider === "transak") {
			const isSellFlow = params.get("isBuyOrSell")?.toLowerCase() === "sell";

			apiFetch("/api/ramps/verify_transaction", {
				method: "POST",
				headers: { "Content-Type": "application/json" },
				body: JSON.stringify({ provider, transactionId }),
			})
				.then((res) => {
					if (!res.ok) throw new Error("verification failed");
					return res.json();
				})
				.then(
					(data: {
						transactionId: string;
						baseCurrencyCode: string;
						baseCurrencyAmount: string;
						depositWalletAddress: string;
						depositWalletAddressTag?: string;
					}) => {
						clearRedirectParams();
						if (isSellFlow && data.depositWalletAddress) {
							setDepositInstructions({
								provider: "transak",
								transactionId: data.transactionId,
								baseCurrencyCode: data.baseCurrencyCode,
								baseCurrencyAmount: data.baseCurrencyAmount,
								depositWalletAddress: data.depositWalletAddress,
								depositWalletAddressTag: data.depositWalletAddressTag,
							});
						} else {
							toast.success(t.toast.transaction_submitted, {
								description: t.toast.transaction_processing,
								duration: 15_000,
							});
						}
					},
				)
				.catch(() => {
					clearRedirectParams();
					toast.error(t.toast.verification_failed);
				});
		} else {
			clearRedirectParams();
			toast.success(t.toast.transaction_submitted, {
				description: t.toast.transaction_processing,
				duration: 15_000,
				action: {
					label: t.toast.track_on_moonpay,
					onClick: () =>
						window.open(
							`https://buy.moonpay.com/transaction_receipt?transactionId=${transactionId}${moonpay_api_key ? `&apiKey=${moonpay_api_key}` : ""}`,
							"_blank",
						),
				},
			});
		}
	}, [t, moonpay_api_key]);

	const parsedInputAmount = Number.parseFloat(
		normalizeDecimalSeparator(amountInput).replace(/,/g, ""),
	);
	const hasValidBaseAmount =
		Number.isFinite(parsedInputAmount) && parsedInputAmount > 0;
	const baseAmount = hasValidBaseAmount ? parsedInputAmount : 0;
	const displayAmount = formatDisplayAmount(amountInput);
	const fiatCurrencySymbol =
		FIAT_CURRENCY_SYMBOLS[fiatCurrency] ?? fiatCurrency;

	const isAmountBelowMin =
		hasValidBaseAmount &&
		limits.minBuyAmount !== null &&
		baseAmount < limits.minBuyAmount;
	const isAmountAboveMax =
		hasValidBaseAmount &&
		limits.maxBuyAmount !== null &&
		baseAmount > limits.maxBuyAmount;
	const isAmountOutOfRange = isAmountBelowMin || isAmountAboveMax;

	const selectedPaymentMethod = paymentMethods.find(
		(m) => m.id === paymentMethod,
	);

	// Load countries
	useEffect(() => {
		if (!wallet?.address) return;

		const controller = new AbortController();

		const loadCountries = async () => {
			try {
				const response = await apiFetch("/api/ramps/countries", {
					method: "POST",
					headers: { "Content-Type": "application/json" },
					body: JSON.stringify({ provider: selectedProviderId ?? "transak" }),
					signal: controller.signal,
				});
				if (!response.ok) return;

				const data = (await response.json()) as {
					countries: Array<{ code: string; name: string }>;
				};

				const mapped: CountryOption[] = data.countries.map((c) => ({
					code: c.code,
					label: c.name,
				}));

				if (mapped.length === 0) return;

				setCountryCode((current) =>
					mapped.some((c) => c.code === current)
						? current
						: (mapped.find((c) => c.code === "FR")?.code ?? mapped[0].code),
				);
			} catch {
				// Keep fallback countries if endpoint is unavailable.
			}
		};

		void loadCountries();

		return () => {
			controller.abort();
		};
	}, [selectedProviderId, wallet?.address]);

	// Fetch limits
	useEffect(() => {
		if (!wallet?.address) return;

		const controller = new AbortController();
		const timeout = setTimeout(async () => {
			try {
				const response = await apiFetch("/api/ramps/limits", {
					method: "POST",
					headers: { "Content-Type": "application/json" },
					body: JSON.stringify({
						provider: selectedProviderId ?? "transak",
						tradeType,
						currencyCode: asset.toLowerCase(),
						baseCurrencyCode: fiatCurrency.toLowerCase(),
						paymentMethod,
					}),
					signal: controller.signal,
				});

				if (!response.ok) {
					setLimits({ minBuyAmount: null, maxBuyAmount: null });
					return;
				}

				const data = (await response.json()) as {
					min_amount: number | null;
					max_amount: number | null;
				};
				setLimits({
					minBuyAmount: data.min_amount,
					maxBuyAmount: data.max_amount,
				});
			} catch {
				if (!controller.signal.aborted) {
					setLimits({ minBuyAmount: null, maxBuyAmount: null });
				}
			}
		}, 300);

		return () => {
			clearTimeout(timeout);
			controller.abort();
		};
	}, [asset, fiatCurrency, paymentMethod, selectedProviderId, wallet?.address]);

	// Fetch dynamic payment methods
	useEffect(() => {
		if (!wallet?.address) return;

		const controller = new AbortController();

		const fetchMethods = async () => {
			try {
				const response = await apiFetch("/api/ramps/payment_methods", {
					method: "POST",
					headers: { "Content-Type": "application/json" },
					body: JSON.stringify({
						provider: selectedProviderId ?? "transak",
						countryCode,
						currencyCode: fiatCurrency.toLowerCase(),
					}),
					signal: controller.signal,
				});

				if (!response.ok) {
					setPaymentMethods(FALLBACK_PAYMENT_METHODS);
					return;
				}

				const data = (await response.json()) as {
					payment_methods: Array<{
						id: string;
						name: string;
						estimated_time: string;
					}>;
				};

				const methods: PaymentMethodOption[] = data.payment_methods.map(
					(m) => ({
						id: m.id,
						name: m.name,
						estimatedTime: m.estimated_time,
					}),
				);

				if (methods.length === 0) {
					setPaymentMethods(FALLBACK_PAYMENT_METHODS);
					return;
				}

				setPaymentMethods(methods);
				setPaymentMethod((current) =>
					methods.some((m) => m.id === current) ? current : methods[0].id,
				);
			} catch {
				if (!controller.signal.aborted) {
					setPaymentMethods(FALLBACK_PAYMENT_METHODS);
				}
			}
		};

		void fetchMethods();

		return () => {
			controller.abort();
		};
	}, [countryCode, fiatCurrency, selectedProviderId, wallet?.address]);

	// Fetch KYC badges
	useEffect(() => {
		if (!wallet?.address) {
			setIsIdVerified(false);
			return;
		}

		setIsIdVerified(false);
		const controller = new AbortController();

		const fetchBadges = async () => {
			try {
				const response = await apiFetch("/api/ramps/badges", {
					method: "POST",
					headers: { "Content-Type": "application/json" },
					body: JSON.stringify({ provider: selectedProviderId ?? "transak" }),
					signal: controller.signal,
				});

				if (!response.ok) {
					setIsIdVerified(false);
					return;
				}

				const data = (await response.json()) as { id_verified: boolean };
				setIsIdVerified(data.id_verified);
			} catch {
				if (!controller.signal.aborted) {
					setIsIdVerified(false);
				}
			}
		};

		void fetchBadges();

		return () => {
			controller.abort();
		};
	}, [wallet?.address, selectedProviderId]);

	// Fetch quotes
	useEffect(() => {
		if (!wallet?.address) {
			setIsQuotesLoading(false);
			setQuotesError(null);
			setQuoteProviders([]);
			return;
		}

		if (!hasValidBaseAmount || isAmountOutOfRange) {
			setIsQuotesLoading(false);
			setQuotesError(null);
			setQuoteProviders([]);
			return;
		}

		const controller = new AbortController();
		const timeout = setTimeout(async () => {
			try {
				setIsQuotesLoading(true);
				setQuotesError(null);
				setQuoteProviders([]);

				const response = await apiFetch("/api/ramps/quotes", {
					method: "POST",
					headers: { "Content-Type": "application/json" },
					body: JSON.stringify({
						tradeType,
						quoteCurrencyCode: asset.toLowerCase(),
						baseCurrencyCode: fiatCurrency.toLowerCase(),
						baseCurrencyAmount: String(baseAmount),
						paymentMethod,
						locale: current_locale,
					}),
					signal: controller.signal,
				});

				if (!response.ok) {
					const errorPayload = (await response.json().catch(() => null)) as {
						error?: string;
					} | null;
					const errorMessage = errorPayload?.error?.toLowerCase() ?? "";
					const noQuotesAvailable =
						response.status === 502 &&
						errorMessage.includes("no quote providers available");

					if (noQuotesAvailable) {
						setQuoteProviders([]);
						setQuotesError(null);
						return;
					}

					throw new Error(`Quotes request failed (${response.status})`);
				}

				const data = (await response.json()) as QuotesApiResponse;
				const providers: QuoteProvider[] = data.providers.map((provider) => ({
					id: provider.id,
					name: provider.name,
					logoSrc: provider.logo_src,
					href: provider.href,
					amountIn: provider.amount_in,
					amountOut: provider.amount_out,
					amountOutInFiat: provider.amount_out_in_fiat,
					crypto: provider.crypto,
					fiat: provider.fiat,
					networkFee: provider.network_fee,
					paymentMethod: provider.payment_method,
					providerFee: provider.provider_fee,
					receiver: provider.receiver,
				}));

				const PROVIDER_ORDER = ["transak", "moonpay"];
				providers.sort(
					(a, b) =>
						(PROVIDER_ORDER.indexOf(a.id) >>> 0) -
						(PROVIDER_ORDER.indexOf(b.id) >>> 0),
				);

				setQuoteProviders(providers);
				setSelectedProviderId((current) =>
					providers.some((p) => p.id === current)
						? current
						: (providers[0]?.id ?? current),
				);
			} catch (error) {
				if (controller.signal.aborted) return;
				setQuoteProviders([]);
				setQuotesError(
					error instanceof Error ? error.message : "Failed to load quotes",
				);
			} finally {
				if (!controller.signal.aborted) {
					setIsQuotesLoading(false);
				}
			}
		}, 350);

		return () => {
			clearTimeout(timeout);
			controller.abort();
		};
	}, [
		wallet?.address,
		asset,
		fiatCurrency,
		hasValidBaseAmount,
		baseAmount,
		paymentMethod,
		isAmountOutOfRange,
		current_locale,
	]);

	const handleContinueWithProvider = useCallback(
		async (provider: QuoteProvider) => {
			cancelledRef.current = false;
			setIsCheckoutLoading(true);
			setRedirectingProvider(provider);

			try {
				const response = await apiFetch("/api/ramps/checkout", {
					method: "POST",
					headers: { "Content-Type": "application/json" },
					body: JSON.stringify({
						provider: provider.id,
						tradeType,
						quoteCurrencyCode: asset.toLowerCase(),
						baseCurrencyCode: fiatCurrency.toLowerCase(),
						baseCurrencyAmount: String(baseAmount),
						paymentMethod,
						locale: current_locale,
					}),
				});

				if (!response.ok) {
					throw new Error(`Checkout request failed (${response.status})`);
				}

				const data = (await response.json()) as { url: string };

				let redirectUrl: URL;
				try {
					redirectUrl = new URL(data.url, window.location.origin);
				} catch {
					throw new Error("Invalid checkout URL");
				}

				if (!["http:", "https:"].includes(redirectUrl.protocol)) {
					throw new Error("Invalid checkout URL protocol");
				}

				if (cancelledRef.current) return;

				redirectTimerRef.current = setTimeout(() => {
					window.location.assign(redirectUrl.toString());
					setRedirectingProvider(null);
					redirectTimerRef.current = null;
				}, 1500);
			} catch {
				setRedirectingProvider(null);
				toast.error(t.checkout_failed);
			} finally {
				setIsCheckoutLoading(false);
			}
		},
		[asset, fiatCurrency, baseAmount, paymentMethod, current_locale, t],
	);

	const handleCancelRedirect = useCallback(() => {
		cancelledRef.current = true;
		if (redirectTimerRef.current) {
			clearTimeout(redirectTimerRef.current);
			redirectTimerRef.current = null;
		}
		setRedirectingProvider(null);
	}, []);

	useEffect(() => {
		return () => {
			if (redirectTimerRef.current) {
				clearTimeout(redirectTimerRef.current);
				redirectTimerRef.current = null;
			}
		};
	}, []);

	const bestEstimate =
		quoteProviders.length > 0 ? quoteProviders[0].amountOut : null;

	return (
		<>
			<section className="mx-auto w-full max-w-lg">
				<Card className="py-0">
					<CardContent className="space-y-8 p-6 sm:p-10">
						{/* ── You pay ── */}
						<div className="space-y-6">
							<Eyebrow as="h3" className="text-center">
								{t.you_pay}
							</Eyebrow>

							{/* Hero amount — centered */}
							<div className="py-4">
								<Input
									ref={amountInputRef}
									type="text"
									inputMode="decimal"
									value={
										amountInput === ""
											? ""
											: `${fiatCurrencySymbol}${displayAmount}`
									}
									onChange={(event) => {
										const raw = event.target.value
											.replace(/,/g, ".")
											.replace(/[^\d.]/g, "");
										const parts = raw.split(".");
										const sanitized =
											parts.length > 2
												? `${parts[0]}.${parts.slice(1).join("")}`
												: raw;
										setAmountInput(sanitized);
									}}
									placeholder={`${fiatCurrencySymbol}0`}
									variant="amount"
								/>

								{/* Limits */}
								{isAmountBelowMin && limits.minBuyAmount !== null && (
									<Text
										as="p"
										size="sm"
										className="mt-2 text-center text-destructive"
									>
										{t.minimum}{" "}
										{`${fiatCurrencySymbol}${limits.minBuyAmount.toLocaleString("en-US", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`}
									</Text>
								)}
								{isAmountAboveMax && limits.maxBuyAmount !== null && (
									<Text
										as="p"
										size="sm"
										className="mt-2 text-center text-destructive"
									>
										{t.maximum}{" "}
										{`${fiatCurrencySymbol}${limits.maxBuyAmount.toLocaleString("en-US", { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`}
									</Text>
								)}
								{limits.minBuyAmount !== null &&
									limits.maxBuyAmount !== null &&
									!isAmountOutOfRange && (
										<Text
											as="p"
											size="sm"
											className="mt-2 text-center tabular-nums"
										>
											{`${fiatCurrencySymbol}${limits.minBuyAmount.toLocaleString("en-US", { maximumFractionDigits: 0 })} – ${fiatCurrencySymbol}${limits.maxBuyAmount.toLocaleString("en-US", { maximumFractionDigits: 0 })}`}
										</Text>
									)}
							</div>

							{/* Controls row — centered */}
							<div className="flex flex-wrap items-center justify-center gap-2">
								<Select
									value={fiatCurrency}
									onValueChange={(val) => {
										if (val) setFiatCurrency(val);
									}}
								>
									<SelectTrigger className="w-auto min-w-0">
										<span className="flex-1 truncate">{fiatCurrency}</span>
									</SelectTrigger>
									<SelectPopup>
										{FIAT_CURRENCIES.map((c) => (
											<SelectItem key={c} value={c}>
												{c}
											</SelectItem>
										))}
									</SelectPopup>
								</Select>

								<Select
									value={paymentMethod}
									onValueChange={(val) => {
										if (val) setPaymentMethod(val);
									}}
								>
									<SelectTrigger className="w-auto min-w-0">
										<span className="flex-1 truncate">
											{selectedPaymentMethod?.name ?? paymentMethod}
										</span>
									</SelectTrigger>
									<SelectPopup>
										{paymentMethods.map((m) => (
											<SelectItem key={m.id} value={m.id}>
												{m.name}
											</SelectItem>
										))}
									</SelectPopup>
								</Select>

								<PaymentLogos methodId={paymentMethod} />
							</div>
						</div>

						{/* ── You receive panel ── */}
						<div className="space-y-3">
							<Eyebrow as="h3">{t.you_receive}</Eyebrow>
							<div className="flex items-center justify-between rounded-2xl p-5 ring-1 ring-foreground/8">
								<div className="text-4xl font-semibold tabular-nums">
									{isQuotesLoading ? (
										<span className="inline-block h-10 w-32 animate-pulse rounded-lg bg-foreground/5" />
									) : bestEstimate != null ? (
										<>
											≈{" "}
											{bestEstimate.toLocaleString("en-US", {
												minimumFractionDigits: 2,
												maximumFractionDigits: 2,
											})}
										</>
									) : (
										<span className="text-muted-foreground">—</span>
									)}
								</div>
								<ToggleGroup
									value={[asset]}
									onValueChange={(value) => {
										if (value.length > 0) setAsset(value[0] as SupportedAsset);
									}}
								>
									{BUY_ASSETS.map((a) => (
										<ToggleGroupItem key={a} value={a}>
											<TokenLogo asset={a} className="size-4" />
											{a}
										</ToggleGroupItem>
									))}
								</ToggleGroup>
							</div>
						</div>

						{/* ── Quotes ── */}
						<div className="space-y-3">
							<Eyebrow as="h3">{t.quotes}</Eyebrow>
							{isQuotesLoading && (
								<div className="rounded-2xl p-4 text-sm text-muted-foreground ring-1 ring-foreground/8">
									{t.loading_quotes}
								</div>
							)}
							{quotesError && (
								<div className="rounded-2xl bg-destructive/10 p-4 text-sm text-destructive">
									{quotesError}
								</div>
							)}
							{!isQuotesLoading &&
								!quotesError &&
								quoteProviders.length === 0 && (
									<div className="rounded-2xl p-4 text-sm text-muted-foreground ring-1 ring-foreground/8">
										{isAmountOutOfRange
											? t.amount_outside_limits
											: hasValidBaseAmount
												? t.no_quotes_available
												: t.enter_amount}
									</div>
								)}
							<div
								role="radiogroup"
								aria-label={t.select_provider}
								className="space-y-2"
							>
								{quoteProviders.map((provider) => {
									const isSelected = selectedProviderId === provider.id;

									return (
										// biome-ignore lint/a11y/useSemanticElements: styled container acts as a radio option
										<div
											key={provider.id}
											role="radio"
											aria-checked={isSelected}
											tabIndex={0}
											onClick={() => setSelectedProviderId(provider.id)}
											onKeyDown={(e) => {
												if (e.key === "Enter" || e.key === " ") {
													e.preventDefault();
													setSelectedProviderId(provider.id);
												}
											}}
											className={`w-full cursor-pointer rounded-2xl p-4 text-left transition-all ${
												isSelected
													? "ring-1 ring-foreground/40"
													: "ring-1 ring-foreground/8"
											}`}
										>
											<div className="flex items-center justify-between gap-3">
												<div className="flex items-center gap-2">
													<img
														src={provider.logoSrc}
														alt={provider.name}
														className="h-7 w-24 object-contain object-left"
														width={96}
														height={28}
													/>
													{isIdVerified && (
														<Badge variant="success">
															<ShieldCheck className="size-3" />
															{t.id_verified}
														</Badge>
													)}
												</div>
												<div className="text-right">
													<span className="text-lg font-semibold tabular-nums">
														{`${provider.amountOut.toLocaleString("en-US", { minimumFractionDigits: 2, maximumFractionDigits: 2 })} ${provider.crypto.symbol}`}
													</span>
													{selectedPaymentMethod?.estimatedTime && (
														<Eyebrow
															as="p"
															size="sm"
															className="flex items-center justify-end gap-1"
														>
															<Clock className="size-3" />
															{selectedPaymentMethod.estimatedTime}
														</Eyebrow>
													)}
												</div>
											</div>
										</div>
									);
								})}
							</div>

							{/* CTA */}
							{quoteProviders.length > 0 && selectedProviderId && (
								<Button
									variant="solid"
									colorScheme="secondary"
									size="lg"
									className="w-full"
									disabled={isCheckoutLoading}
									onClick={() => {
										const provider = quoteProviders.find(
											(p) => p.id === selectedProviderId,
										);
										if (provider) handleContinueWithProvider(provider);
									}}
								>
									{isCheckoutLoading ? (
										<SpinnerGap className="size-4 animate-spin" />
									) : (
										t.continue_with.replace(
											"%{provider}",
											quoteProviders.find((p) => p.id === selectedProviderId)
												?.name ?? "",
										)
									)}
								</Button>
							)}
						</div>
					</CardContent>
				</Card>
			</section>

			{/* Loading interstitial */}
			<AlertDialog
				open={redirectingProvider !== null}
				onOpenChange={(open) => {
					if (!open) handleCancelRedirect();
				}}
			>
				<AlertDialogContent>
					<AlertDialogHeader>
						<AlertDialogTitle>
							{t.redirect_modal.title.replace(
								"%{provider}",
								redirectingProvider?.name ?? "",
							)}
						</AlertDialogTitle>
						<AlertDialogDescription>
							{t.redirect_modal.description}
						</AlertDialogDescription>
					</AlertDialogHeader>
					<div className="flex items-center justify-center gap-6 py-6">
						<img
							src="/images/ern-logo.svg"
							alt="ern"
							className="h-10 w-28 object-contain"
							width={112}
							height={40}
						/>
						<div className="text-2xl text-muted-foreground">→</div>
						{redirectingProvider && (
							<img
								src={redirectingProvider.logoSrc}
								alt={redirectingProvider.name}
								className="h-10 w-28 object-contain"
								width={112}
								height={40}
							/>
						)}
					</div>
					<AlertDialogFooter>
						<AlertDialogCancel onClick={handleCancelRedirect}>
							{t.redirect_modal.cancel}
						</AlertDialogCancel>
					</AlertDialogFooter>
				</AlertDialogContent>
			</AlertDialog>

			{/* Sell deposit confirmation */}
			<AlertDialog
				open={depositInstructions !== null}
				onOpenChange={(open) => {
					if (!open) {
						setDepositInstructions(null);
						erc20Transfer.reset();
					}
				}}
			>
				<AlertDialogContent>
					<AlertDialogHeader>
						<AlertDialogTitle>{t.deposit_modal.title}</AlertDialogTitle>
						<AlertDialogDescription>
							{t.deposit_modal.description}
						</AlertDialogDescription>
					</AlertDialogHeader>
					{depositInstructions && (
						<div className="space-y-4 py-2">
							<div className="rounded-xl bg-muted p-4 space-y-3">
								<div className="flex items-center justify-between">
									<span className="text-sm text-muted-foreground">
										{t.deposit_modal.amount}
									</span>
									<span className="text-sm font-semibold">
										{depositInstructions.baseCurrencyAmount}{" "}
										{depositInstructions.baseCurrencyCode.toUpperCase()}
									</span>
								</div>
								<div className="flex items-center justify-between gap-2">
									<span className="text-sm text-muted-foreground">
										{t.deposit_modal.to}
									</span>
									<Button
										variant="ghost"
										size="sm"
										className="h-auto gap-1.5 px-0 py-0 font-mono text-sm"
										onClick={() => {
											navigator.clipboard.writeText(
												depositInstructions.depositWalletAddress,
											);
											setDepositCopied(true);
											if (depositCopiedTimeoutRef.current) {
												clearTimeout(depositCopiedTimeoutRef.current);
											}
											depositCopiedTimeoutRef.current = setTimeout(
												() => setDepositCopied(false),
												2000,
											);
										}}
									>
										{shortenAddress(depositInstructions.depositWalletAddress)}
										{depositCopied ? (
											<Check className="size-3.5 text-success" />
										) : (
											<Copy className="size-3.5" />
										)}
									</Button>
								</div>
								{depositInstructions.depositWalletAddressTag && (
									<div className="flex items-center justify-between">
										<span className="text-sm text-muted-foreground">
											{t.deposit_modal.tag}
										</span>
										<span className="text-sm font-mono">
											{depositInstructions.depositWalletAddressTag}
										</span>
									</div>
								)}
							</div>

							{isWagmiConnected && isWrongNetwork ? (
								<Button
									variant="solid"
									colorScheme="primary"
									size="default"
									className="w-full"
									onClick={switchToCorrectNetwork}
								>
									{t.deposit_modal.switch_network.replace(
										"%{network}",
										expectedChainName,
									)}
								</Button>
							) : isWagmiConnected ? (
								<Button
									variant="solid"
									colorScheme="primary"
									size="default"
									className="w-full"
									disabled={erc20Transfer.isPending || isDepositConfirming}
									onClick={() => {
										const code =
											depositInstructions.baseCurrencyCode.toUpperCase();
										const addr =
											code === "USDC"
												? tokenAddresses.usdc
												: code === "USDT"
													? tokenAddresses.usdt
													: code === "WBTC"
														? tokenAddresses.wbtc
														: null;
										if (!addr) return;
										const tokenDecimals =
											code === "USDC"
												? TOKEN_DECIMALS.USDC
												: code === "WBTC"
													? TOKEN_DECIMALS.wBTC
													: TOKEN_DECIMALS.USDT;
										const amount = parseTokenAmount(
											depositInstructions.baseCurrencyAmount,
											tokenDecimals,
										);
										if (!isAddress(depositInstructions.depositWalletAddress)) {
											toast.error("Invalid deposit wallet address");
											return;
										}
										erc20Transfer.writeContract({
											address: addr,
											args: [
												depositInstructions.depositWalletAddress as Address,
												amount,
											],
										});
									}}
								>
									{erc20Transfer.isPending ? (
										<>
											<SpinnerGap className="mr-2 size-4 animate-spin" />
											{t.deposit_modal.confirm_in_wallet}
										</>
									) : isDepositConfirming ? (
										<>
											<SpinnerGap className="mr-2 size-4 animate-spin" />
											{t.deposit_modal.confirming}
										</>
									) : (
										t.deposit_modal.send
											.replace(
												"%{amount}",
												depositInstructions.baseCurrencyAmount,
											)
											.replace(
												"%{code}",
												depositInstructions.baseCurrencyCode.toUpperCase(),
											)
									)}
								</Button>
							) : (
								<p className="text-center text-sm text-muted-foreground">
									{t.deposit_modal.connect_prompt}
								</p>
							)}

							{erc20Transfer.isError && (
								<p className="text-center text-sm text-destructive">
									{t.deposit_modal.transaction_failed}
								</p>
							)}
						</div>
					)}
					<AlertDialogFooter>
						<AlertDialogCancel
							onClick={() => {
								setDepositInstructions(null);
								erc20Transfer.reset();
							}}
						>
							{t.deposit_modal.cancel}
						</AlertDialogCancel>
					</AlertDialogFooter>
				</AlertDialogContent>
			</AlertDialog>
		</>
	);
}
