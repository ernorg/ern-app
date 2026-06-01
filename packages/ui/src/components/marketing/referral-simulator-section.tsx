"use client";

import { Slider } from "@ui/components/ui/slider";
import { useAnimatedNumber } from "@ui/hooks/use-animated-number";
import {
	type ChangeEvent,
	type ReactNode,
	startTransition,
	useDeferredValue,
	useId,
	useMemo,
	useState,
} from "react";
import { Eyebrow } from "./eyebrow";
import {
	clamp,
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
	sliderMaxReferrals: 200,
	minDeposit: 100,
	maxDeposit: 1_000_000,
	sliderMaxDeposit: 500_000,
} as const;

/* Log-scale slider helpers for deposit */
function depositToSlider(value: number) {
	const clamped = clamp(value, DEFAULTS.minDeposit, DEFAULTS.sliderMaxDeposit);
	const minLog = Math.log10(DEFAULTS.minDeposit);
	const maxLog = Math.log10(DEFAULTS.sliderMaxDeposit);
	return ((Math.log10(clamped) - minLog) / (maxLog - minLog)) * 100;
}

function sliderToDeposit(value: number) {
	const minLog = Math.log10(DEFAULTS.minDeposit);
	const maxLog = Math.log10(DEFAULTS.sliderMaxDeposit);
	const exponent = minLog + ((maxLog - minLog) * value) / 100;
	return Math.round(10 ** exponent / 100) * 100;
}

/* Linear slider for referrals (maps minReferrals→0, sliderMaxReferrals→100) */
function referralsToSlider(value: number) {
	const clamped = clamp(
		value,
		DEFAULTS.minReferrals,
		DEFAULTS.sliderMaxReferrals,
	);
	const range = DEFAULTS.sliderMaxReferrals - DEFAULTS.minReferrals;
	return ((clamped - DEFAULTS.minReferrals) / range) * 100;
}

function sliderToReferrals(value: number) {
	const range = DEFAULTS.sliderMaxReferrals - DEFAULTS.minReferrals;
	return Math.round(DEFAULTS.minReferrals + (value / 100) * range);
}

/* ------------------------------------------------------------------ */
/*  Labels                                                             */
/* ------------------------------------------------------------------ */

interface ReferralSimulatorLabels {
	numberOfReferrals: string;
	usersUnit: string;
	avgDeposit: string;
	depositUnit: string;
	yourEarnings: string;
	perYear: string;
	monthly: string;
	weekly: string;
	referralsSliderMin: string;
	referralsSliderMax: string;
	depositSliderMin: string;
	depositSliderMax: string;
}

const defaultReferralLabels: ReferralSimulatorLabels = {
	numberOfReferrals: "Number of Referrals",
	usersUnit: "USERS",
	avgDeposit: "Avg. Deposit per Referral",
	depositUnit: "USDC",
	yourEarnings: "Your Earnings — Paid in Bitcoin",
	perYear: "per year",
	monthly: "mo",
	weekly: "wk",
	referralsSliderMin: "1",
	referralsSliderMax: "200",
	depositSliderMin: "$100",
	depositSliderMax: "$500k",
};

/* ------------------------------------------------------------------ */
/*  Types                                                              */
/* ------------------------------------------------------------------ */

interface ReferralCalculatorCardProps {
	/** Referral rate as decimal (0.1 = 10%) */
	referralRate?: number;
	/** Average APY as decimal (0.05 = 5%) */
	avgApy?: number;
	labels?: Partial<ReferralSimulatorLabels>;
	/** CTA rendered below the earnings */
	cta?: ReactNode;
}

/* ------------------------------------------------------------------ */
/*  ReferralCalculatorCard — self-contained card with controls + result */
/* ------------------------------------------------------------------ */

function ReferralCalculatorCard({
	referralRate = DEFAULTS.referralRate,
	avgApy = DEFAULTS.avgApy,
	labels: labelOverrides,
	cta,
}: ReferralCalculatorCardProps) {
	const labels = { ...defaultReferralLabels, ...labelOverrides };
	const instanceId = useId();
	const referralsLabelId = `${instanceId}-referrals-label`;
	const depositLabelId = `${instanceId}-deposit-label`;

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

	const earnings = useMemo(() => {
		const totalReferred = deferredReferrals * deferredDeposit;
		const totalYield = totalReferred * avgApy;
		const yearly = totalYield * referralRate;
		return {
			yearly,
			monthly: yearly / 12,
			weekly: yearly / 52,
		};
	}, [deferredReferrals, deferredDeposit, avgApy, referralRate]);

	const animatedYearly = useAnimatedNumber(earnings.yearly, 650);

	const syncReferrals = (next: number) => {
		const clamped = clamp(next, DEFAULTS.minReferrals, DEFAULTS.maxReferrals);
		setReferralsInput(formatInteger(clamped));
		startTransition(() => setReferrals(clamped));
	};
	const syncDeposit = (next: number) => {
		const clamped = clamp(next, DEFAULTS.minDeposit, DEFAULTS.maxDeposit);
		setDepositInput(formatInteger(clamped));
		startTransition(() => setDeposit(clamped));
	};

	const handleReferralsInput = (e: ChangeEvent<HTMLInputElement>) => {
		const raw = e.target.value.replace(/[^\d]/g, "");
		if (!raw.length) {
			setReferralsInput("");
			return;
		}
		const parsed = parseNumeric(raw);
		if (Number.isNaN(parsed)) return;
		setReferralsInput(formatInteger(parsed));
		if (parsed >= DEFAULTS.minReferrals)
			startTransition(() =>
				setReferrals(
					clamp(parsed, DEFAULTS.minReferrals, DEFAULTS.maxReferrals),
				),
			);
	};
	const handleDepositInput = (e: ChangeEvent<HTMLInputElement>) => {
		const raw = e.target.value.replace(/[^\d]/g, "");
		if (!raw.length) {
			setDepositInput("");
			return;
		}
		const parsed = parseNumeric(raw);
		if (Number.isNaN(parsed)) return;
		setDepositInput(formatInteger(parsed));
		if (parsed >= DEFAULTS.minDeposit)
			startTransition(() =>
				setDeposit(clamp(parsed, DEFAULTS.minDeposit, DEFAULTS.maxDeposit)),
			);
	};

	return (
		<div className="flex flex-col gap-6 rounded-xl bg-card p-5 sm:p-6">
			{/* Controls */}
			<div className="flex flex-col gap-5">
				<div>
					<Eyebrow as="p" id={referralsLabelId} size="sm">
						{labels.numberOfReferrals}
					</Eyebrow>
					<div className="mt-2 flex items-center gap-2">
						<input
							aria-labelledby={referralsLabelId}
							className="min-w-0 flex-1 bg-transparent font-display text-lg leading-none tracking-tight text-foreground outline-none tabular-nums placeholder:text-muted-foreground/60"
							inputMode="numeric"
							onBlur={() =>
								syncReferrals(parseNumeric(referralsInput) || referrals)
							}
							onChange={handleReferralsInput}
							onFocus={(e) => {
								e.target.select();
							}}
							placeholder={formatInteger(DEFAULTS.defaultReferrals)}
							value={referralsInput}
						/>
						<Eyebrow as="span" size="sm">
							{labels.usersUnit}
						</Eyebrow>
					</div>
					<div className="mt-3">
						<Slider
							aria-label={labels.numberOfReferrals}
							min={0}
							max={100}
							step={0.5}
							value={[referralsToSlider(referrals)]}
							onValueChange={(v) =>
								syncReferrals(
									sliderToReferrals(Array.isArray(v) ? (v[0] ?? 0) : v),
								)
							}
						/>
						<div className="mt-1.5 flex justify-between">
							<Eyebrow as="span" size="sm">
								{labels.referralsSliderMin}
							</Eyebrow>
							<Eyebrow as="span" size="sm">
								{labels.referralsSliderMax}
							</Eyebrow>
						</div>
					</div>
				</div>
				<div>
					<Eyebrow as="p" id={depositLabelId} size="sm">
						{labels.avgDeposit}
					</Eyebrow>
					<div className="mt-2 flex items-center gap-2">
						<div className="flex min-w-0 flex-1 items-baseline gap-1">
							<span className="text-foreground/60">$</span>
							<input
								aria-labelledby={depositLabelId}
								className="min-w-0 flex-1 bg-transparent font-display text-lg leading-none tracking-tight text-foreground outline-none tabular-nums placeholder:text-muted-foreground/60"
								inputMode="numeric"
								onBlur={() =>
									syncDeposit(parseNumeric(depositInput) || deposit)
								}
								onChange={handleDepositInput}
								onFocus={(e) => {
									e.target.select();
								}}
								placeholder={formatInteger(DEFAULTS.defaultAvgDeposit)}
								value={depositInput}
							/>
						</div>
						<Eyebrow as="span" size="sm">
							{labels.depositUnit}
						</Eyebrow>
					</div>
					<div className="mt-3">
						<Slider
							aria-label={labels.avgDeposit}
							min={0}
							max={100}
							step={0.1}
							value={[depositToSlider(deposit)]}
							onValueChange={(v) =>
								syncDeposit(sliderToDeposit(Array.isArray(v) ? (v[0] ?? 0) : v))
							}
						/>
						<div className="mt-1.5 flex justify-between">
							<Eyebrow as="span" size="sm">
								{labels.depositSliderMin}
							</Eyebrow>
							<Eyebrow as="span" size="sm">
								{labels.depositSliderMax}
							</Eyebrow>
						</div>
					</div>
				</div>
			</div>

			{/* Earnings result */}
			<div className="flex flex-col gap-2 pt-2">
				<Eyebrow as="p" size="sm">
					{labels.yourEarnings}
				</Eyebrow>
				<p
					aria-live="polite"
					className="font-display text-[clamp(48px,7vw,72px)] font-medium leading-[0.9] tracking-[-0.04em] text-primary"
				>
					{currencyFormatter.format(Math.round(animatedYearly))}
				</p>
				<div className="flex items-center gap-4 font-mono text-sm text-muted-foreground">
					<span>{labels.perYear}</span>
					<span className="text-foreground/20">·</span>
					<span>
						~{currencyFormatter.format(Math.round(earnings.monthly))}/
						{labels.monthly}
					</span>
					<span className="text-foreground/20">·</span>
					<span>
						~{currencyFormatter.format(Math.round(earnings.weekly))}/
						{labels.weekly}
					</span>
				</div>
			</div>

			{/* CTA */}
			{cta}
		</div>
	);
}

export {
	ReferralCalculatorCard,
	type ReferralCalculatorCardProps,
	type ReferralSimulatorLabels,
};
