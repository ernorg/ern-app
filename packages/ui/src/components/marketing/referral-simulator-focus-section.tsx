"use client";

import { useAnimatedNumber } from "@ui/hooks/use-animated-number";
import { cn } from "@ui/lib/utils";
import {
	type ChangeEvent,
	startTransition,
	useCallback,
	useDeferredValue,
	useEffect,
	useMemo,
	useRef,
	useState,
} from "react";
import { Eyebrow } from "./eyebrow";
import {
	clamp,
	compactCurrencyFormatter,
	currencyFormatter,
	formatInteger,
	parseNumeric,
} from "./simulator-utils";

/* ------------------------------------------------------------------ */
/*  Constants                                                          */
/* ------------------------------------------------------------------ */

const DEFAULTS = {
	referralRate: 0.1,
	avgApy: 0.05,
	defaultReferrals: 10,
	defaultAvgDeposit: 5_000,
	minReferrals: 1,
	maxReferrals: 1_000,
	minDeposit: 100,
	maxDeposit: 1_000_000,
} as const;

/* ------------------------------------------------------------------ */
/*  InlineInput — editable value that looks like text                  */
/* ------------------------------------------------------------------ */

function InlineInput({
	value,
	onChange,
	onBlur,
	prefix,
	defaultValue,
	"aria-label": ariaLabel,
}: {
	value: string;
	onChange: (e: ChangeEvent<HTMLInputElement>) => void;
	onBlur: () => void;
	prefix?: string;
	defaultValue: number;
	"aria-label"?: string;
}) {
	const measureRef = useRef<HTMLSpanElement>(null);
	const [width, setWidth] = useState(0);

	const displayValue = prefix ? `${prefix}${value}` : value;

	useEffect(() => {
		if (measureRef.current) {
			setWidth(measureRef.current.offsetWidth + 4);
		}
	});

	return (
		<span className="relative inline-flex items-baseline border-b-[1.5px] border-primary/35 pb-0.5">
			{/* Hidden measurer */}
			<span
				ref={measureRef}
				className="pointer-events-none invisible absolute whitespace-pre font-display text-[28px] font-medium leading-[38px]"
				aria-hidden
			>
				{displayValue || `${prefix ?? ""}${formatInteger(defaultValue)}`}
			</span>

			{prefix && (
				<span className="pointer-events-none font-display text-[28px] font-medium leading-[38px] text-primary">
					{prefix}
				</span>
			)}

			<input
				aria-label={ariaLabel}
				className="bg-transparent font-display text-[28px] font-medium leading-[38px] text-primary tabular-nums placeholder:text-primary/40 outline-none focus-visible:ring-[3px] focus-visible:ring-primary/24 focus-visible:rounded-sm"
				inputMode="numeric"
				onChange={onChange}
				onBlur={onBlur}
				onFocus={(e) => e.target.select()}
				placeholder={formatInteger(defaultValue)}
				style={{ width: Math.max(width, 24) }}
				value={value}
			/>
		</span>
	);
}

/* ------------------------------------------------------------------ */
/*  CopyLinkPill                                                       */
/* ------------------------------------------------------------------ */

function CopyLinkPill({
	url,
	copyLabel,
	copiedLabel,
}: {
	url: string;
	copyLabel: string;
	copiedLabel: string;
}) {
	const [copied, setCopied] = useState(false);
	const timerRef = useRef<ReturnType<typeof setTimeout>>(null);

	useEffect(() => {
		return () => {
			if (timerRef.current) clearTimeout(timerRef.current);
		};
	}, []);

	function handleCopy() {
		const fullUrl = url.startsWith("http") ? url : `https://${url}`;
		navigator.clipboard.writeText(fullUrl).catch(() => {
			/* clipboard unavailable (insecure context / denied) — silent fail */
		});
		if (timerRef.current) clearTimeout(timerRef.current);
		setCopied(true);
		timerRef.current = setTimeout(() => setCopied(false), 2000);
	}

	return (
		<button
			type="button"
			onClick={handleCopy}
			className="group flex w-full max-w-md items-center gap-3 rounded-full bg-foreground/5 py-3.5 pr-4 pl-6 transition-colors hover:bg-foreground/10"
		>
			<span className="flex-1 truncate text-left font-mono text-sm tabular-nums text-muted-foreground">
				{url}
			</span>
			<span className="flex shrink-0 items-center rounded-full bg-foreground px-4 py-2 text-sm font-medium text-background transition-opacity group-hover:opacity-90">
				{copied ? copiedLabel : copyLabel}
			</span>
		</button>
	);
}

/* ------------------------------------------------------------------ */
/*  ReferralSimulatorFocusSection                                      */
/* ------------------------------------------------------------------ */

interface ReferralSimulatorFocusSectionProps {
	/** Eyebrow label */
	eyebrow?: string;
	/** Referral link URL (displayed without https://) */
	referralUrl?: string;
	/** Copy button label */
	copyLabel?: string;
	/** Copied confirmation label */
	copiedLabel?: string;
	/** Referral rate as decimal (0.1 = 10%) */
	referralRate?: number;
	/** Average APY as decimal (0.05 = 5%) */
	avgApy?: number;
	className?: string;
}

function ReferralSimulatorFocusSection({
	eyebrow = "Referral Simulator",
	referralUrl = "use.ern.app/r/your-code",
	copyLabel = "Copy link",
	copiedLabel = "Copied!",
	referralRate = DEFAULTS.referralRate,
	avgApy = DEFAULTS.avgApy,
	className,
}: ReferralSimulatorFocusSectionProps) {
	/* ---- State ---- */
	const [referrals, setReferrals] = useState<number>(DEFAULTS.defaultReferrals);
	const [referralsInput, setReferralsInput] = useState(
		formatInteger(DEFAULTS.defaultReferrals),
	);

	const [deposit, setDeposit] = useState<number>(DEFAULTS.defaultAvgDeposit);
	const [depositInput, setDepositInput] = useState(
		formatInteger(DEFAULTS.defaultAvgDeposit),
	);

	const deferredReferrals = useDeferredValue(referrals);
	const deferredDeposit = useDeferredValue(deposit);

	/* ---- Compute ---- */
	const earnings = useMemo(() => {
		const totalReferred = deferredReferrals * deferredDeposit;
		const totalYield = totalReferred * avgApy;
		const yearly = totalYield * referralRate;
		const monthly = yearly / 12;
		const weekly = yearly / 52;
		return { totalReferred, yearly, monthly, weekly };
	}, [deferredReferrals, deferredDeposit, avgApy, referralRate]);

	const animatedYearly = useAnimatedNumber(earnings.yearly, 650);

	/* ---- Sync helpers ---- */
	const syncReferrals = useCallback((next: number) => {
		const clamped = clamp(next, DEFAULTS.minReferrals, DEFAULTS.maxReferrals);
		setReferralsInput(formatInteger(clamped));
		startTransition(() => setReferrals(clamped));
	}, []);

	const syncDeposit = useCallback((next: number) => {
		const clamped = clamp(next, DEFAULTS.minDeposit, DEFAULTS.maxDeposit);
		setDepositInput(formatInteger(clamped));
		startTransition(() => setDeposit(clamped));
	}, []);

	/* ---- Input handlers ---- */
	const handleReferralsInput = (e: ChangeEvent<HTMLInputElement>) => {
		const raw = e.target.value.replace(/[^\d]/g, "");
		if (raw.length === 0) {
			setReferralsInput("");
			return;
		}
		const parsed = parseNumeric(raw);
		if (Number.isNaN(parsed)) return;
		const clamped = clamp(parsed, DEFAULTS.minReferrals, DEFAULTS.maxReferrals);
		setReferralsInput(formatInteger(clamped));
		startTransition(() => setReferrals(clamped));
	};

	const handleDepositInput = (e: ChangeEvent<HTMLInputElement>) => {
		const raw = e.target.value.replace(/[^\d]/g, "");
		if (raw.length === 0) {
			setDepositInput("");
			return;
		}
		const parsed = parseNumeric(raw);
		if (Number.isNaN(parsed)) return;
		const clamped = clamp(parsed, DEFAULTS.minDeposit, DEFAULTS.maxDeposit);
		setDepositInput(formatInteger(clamped));
		startTransition(() => setDeposit(clamped));
	};

	return (
		<section
			className={cn(
				"flex min-h-[75vh] items-center justify-center bg-card py-24 md:py-32",
				className,
			)}
		>
			<div className="flex w-full max-w-xl flex-col items-center px-4 text-center sm:px-6">
				{/* Eyebrow */}
				<Eyebrow as="p">{eyebrow}</Eyebrow>

				{/* Question — line 1 */}
				<p className="mt-6 font-display text-xl font-light leading-[30px] text-foreground sm:text-[28px] sm:leading-[38px]">
					What if you referred{" "}
					<InlineInput
						aria-label="Number of referrals"
						value={referralsInput}
						onChange={handleReferralsInput}
						onBlur={() =>
							syncReferrals(
								parseNumeric(referralsInput) || DEFAULTS.defaultReferrals,
							)
						}
						defaultValue={DEFAULTS.defaultReferrals}
					/>{" "}
					people?
				</p>

				{/* Question — line 2 */}
				<p className="mt-1 font-display text-xl font-light leading-[30px] text-foreground sm:text-[28px] sm:leading-[38px]">
					each depositing{" "}
					<InlineInput
						aria-label="Average deposit amount"
						value={depositInput}
						onChange={handleDepositInput}
						onBlur={() =>
							syncDeposit(
								parseNumeric(depositInput) || DEFAULTS.defaultAvgDeposit,
							)
						}
						prefix="$"
						defaultValue={DEFAULTS.defaultAvgDeposit}
					/>
				</p>

				{/* Massive result — primary/orange */}
				<p className="mt-10 font-display text-[clamp(80px,12vw,160px)] font-medium leading-[0.95] tracking-[-0.03em] text-primary md:mt-14">
					{currencyFormatter.format(Math.round(animatedYearly))}
				</p>

				{/* Subtitle */}
				<p className="mt-4 text-base text-muted-foreground">
					per year, paid in Bitcoin
				</p>

				{/* Divider */}
				<div className="mt-8 h-px w-[min(400px,80vw)] bg-foreground/12" />

				{/* Secondary stats */}
				<div className="mt-6 flex items-center gap-4 font-mono text-sm text-muted-foreground">
					<span>
						~{currencyFormatter.format(Math.round(earnings.monthly))}/mo
					</span>
					<span className="text-foreground/20">·</span>
					<span>
						~{currencyFormatter.format(Math.round(earnings.weekly))}/wk
					</span>
					<span className="text-foreground/20">·</span>
					<span>
						{compactCurrencyFormatter.format(earnings.totalReferred)} referred
					</span>
				</div>

				{/* Copy link CTA */}
				<div className="mt-12 w-full max-w-md">
					<CopyLinkPill
						url={referralUrl}
						copyLabel={copyLabel}
						copiedLabel={copiedLabel}
					/>
				</div>
			</div>
		</section>
	);
}

export {
	ReferralSimulatorFocusSection,
	type ReferralSimulatorFocusSectionProps,
};
