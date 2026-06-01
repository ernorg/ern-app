"use client";

import { useTranslations } from "next-intl";
import { type ChangeEvent, useMemo, useState } from "react";
import Input from "@/components/ui/input";
import { SHARE_TO_EARN_SIMULATOR } from "@/config/simulators";
import { currencyFormatter } from "@/helpers/formatter";
import { useDebounce } from "@/hooks/use-debounce";
import { cn } from "@/lib/utils";

// Format number with commas
const formatWithCommas = (value: number): string => {
	return new Intl.NumberFormat("en-US").format(value);
};

// Parse string with commas to number
const parseWithCommas = (value: string): number => {
	return Number.parseFloat(value.replace(/,/g, "")) || 0;
};

export default function ReferralSimulator() {
	const t = useTranslations();

	const [referralsInput, setReferralsInput] = useState<string>(
		formatWithCommas(SHARE_TO_EARN_SIMULATOR.defaultReferrals),
	);
	const [avgDepositInput, setAvgDepositInput] = useState<string>(
		formatWithCommas(SHARE_TO_EARN_SIMULATOR.defaultAvgDeposit),
	);

	const debouncedReferrals = useDebounce(
		referralsInput,
		SHARE_TO_EARN_SIMULATOR.debounceDelay,
	);
	const debouncedAvgDeposit = useDebounce(
		avgDepositInput,
		SHARE_TO_EARN_SIMULATOR.debounceDelay,
	);

	const numReferrals =
		parseWithCommas(debouncedReferrals) ||
		SHARE_TO_EARN_SIMULATOR.defaultReferrals;
	const numAvgDeposit =
		parseWithCommas(debouncedAvgDeposit) ||
		SHARE_TO_EARN_SIMULATOR.defaultAvgDeposit;

	// Calculate earnings
	const earnings = useMemo(() => {
		const totalReferredDeposits = numReferrals * numAvgDeposit;
		const yearlyYieldGenerated =
			totalReferredDeposits * SHARE_TO_EARN_SIMULATOR.avgApy;
		const yearlyReferralEarnings =
			yearlyYieldGenerated * SHARE_TO_EARN_SIMULATOR.referralRate;
		const monthlyReferralEarnings = yearlyReferralEarnings / 12;
		const weeklyReferralEarnings = yearlyReferralEarnings / 52;

		return {
			totalReferredDeposits,
			yearlyYieldGenerated,
			yearlyReferralEarnings,
			monthlyReferralEarnings,
			weeklyReferralEarnings,
		};
	}, [numReferrals, numAvgDeposit]);

	const handleReferralsChange = (e: ChangeEvent<HTMLInputElement>) => {
		const rawValue = e.target.value.replace(/,/g, "");

		// Only allow digits
		if (!/^\d*$/.test(rawValue)) return;

		const numValue = Number.parseInt(rawValue, 10) || 0;

		if (numValue < 0) {
			setReferralsInput("0");
		} else if (numValue > SHARE_TO_EARN_SIMULATOR.maxReferrals) {
			setReferralsInput(formatWithCommas(SHARE_TO_EARN_SIMULATOR.maxReferrals));
		} else if (rawValue === "") {
			setReferralsInput("");
		} else {
			setReferralsInput(formatWithCommas(numValue));
		}
	};

	const handleAvgDepositChange = (e: ChangeEvent<HTMLInputElement>) => {
		const rawValue = e.target.value.replace(/,/g, "");

		// Only allow digits
		if (!/^\d*$/.test(rawValue)) return;

		const numValue = Number.parseFloat(rawValue) || 0;

		if (numValue < 0) {
			setAvgDepositInput("0");
		} else if (numValue > SHARE_TO_EARN_SIMULATOR.maxAvgDeposit) {
			setAvgDepositInput(
				formatWithCommas(SHARE_TO_EARN_SIMULATOR.maxAvgDeposit),
			);
		} else if (rawValue === "") {
			setAvgDepositInput("");
		} else {
			setAvgDepositInput(formatWithCommas(numValue));
		}
	};

	const hasReferralsValue = referralsInput.trim().length > 0;
	const hasDepositValue = avgDepositInput.trim().length > 0;

	return (
		<div className="flex h-full w-full flex-col rounded-2xl border border-black/10 bg-white p-5 lg:p-8">
			{/* Desktop: Side by side layout */}
			<div className="flex flex-1 flex-col gap-6 lg:flex-row lg:items-start lg:gap-12">
				{/* Left Column - Title + Inputs */}
				<div className="flex-1 space-y-6">
					<h3 className="font-display text-2xl leading-tight tracking-[0.01em] text-black lg:text-3xl">
						{t("pages_share_to_earn_simulator_title")}
					</h3>

					{/* Number of Referrals */}
					<div className="space-y-2">
						<p className="font-sans text-black/60 text-sm">
							{t("pages_share_to_earn_simulator_referrals_label")}
						</p>
						<Input
							type="text"
							inputMode="numeric"
							value={referralsInput}
							onChange={handleReferralsChange}
							className={cn(
								"w-full rounded-xl border border-black/10 bg-black/2 px-4 py-3 font-sans font-medium text-base placeholder:text-black/30 lg:py-4 lg:text-lg",
								hasReferralsValue ? "text-black" : "text-black/30",
							)}
							placeholder={t("components_simulator_input_placeholder_10")}
						/>
					</div>

					{/* Average Deposit per Referral */}
					<div className="space-y-2">
						<p className="font-sans text-black/60 text-sm">
							{t("pages_share_to_earn_simulator_avg_deposit_label")}
						</p>
						<div className="relative">
							<span
								className={cn(
									"-translate-y-1/2 pointer-events-none absolute top-1/2 left-4 font-sans font-medium text-base transition-colors lg:text-lg",
									hasDepositValue ? "text-black" : "text-black/30",
								)}
							>
								$
							</span>
							<Input
								type="text"
								inputMode="numeric"
								value={avgDepositInput}
								onChange={handleAvgDepositChange}
								className="w-full rounded-xl border border-black/10 bg-black/[0.02] py-3 pr-4 pl-9 font-sans font-medium text-base text-black placeholder:text-black/30 lg:py-4 lg:text-lg"
								placeholder={t("components_simulator_input_placeholder_5000")}
							/>
						</div>
					</div>
				</div>

				{/* Right Column - Results */}
				<div className="flex-1 space-y-4">
					{/* Main Earnings Card */}
					<div className="relative overflow-hidden rounded-xl bg-[var(--color-primary)] p-5 lg:p-6">
						<div className="relative z-10">
							<p className="font-sans text-white/70 text-sm">
								{t("pages_share_to_earn_simulator_your_earnings")}
							</p>
							<p className="mt-2 font-sans font-bold text-3xl text-white lg:text-4xl">
								{currencyFormatter.format(earnings.yearlyReferralEarnings)}
								<span className="font-normal text-lg text-white/70">
									{" "}
									{t("common_per_year")}
								</span>
							</p>
						</div>
					</div>

					{/* Stats Breakdown */}
					<div className="space-y-0 rounded-xl border border-black/10 bg-black/[0.01]">
						<div className="flex items-center justify-between border-black/10 border-b px-4 py-3">
							<span className="font-sans text-black/60 text-sm">
								{t("pages_share_to_earn_simulator_monthly_earnings")}
							</span>
							<span className="font-sans font-semibold text-sm text-black">
								{currencyFormatter.format(earnings.monthlyReferralEarnings)}
							</span>
						</div>

						<div className="flex items-center justify-between border-black/10 border-b px-4 py-3">
							<span className="font-sans text-black/60 text-sm">
								{t("pages_share_to_earn_simulator_weekly_earnings")}
							</span>
							<span className="font-sans font-semibold text-sm text-black">
								{currencyFormatter.format(earnings.weeklyReferralEarnings)}
							</span>
						</div>

						<div className="flex items-center justify-between border-black/10 border-b px-4 py-3">
							<span className="font-sans text-black/60 text-sm">
								{t("pages_share_to_earn_simulator_total_referred_tvl")}
							</span>
							<span className="font-sans font-semibold text-sm text-black">
								{currencyFormatter.format(earnings.totalReferredDeposits)}
							</span>
						</div>

						<div className="flex items-center justify-between px-4 py-3">
							<span className="font-sans text-black/60 text-sm">
								{t("pages_share_to_earn_simulator_yield_generated")}
							</span>
							<span className="font-sans font-semibold text-sm text-black">
								{currencyFormatter.format(earnings.yearlyYieldGenerated)}{" "}
								{t("common_per_year_short")}
							</span>
						</div>
					</div>
				</div>
			</div>
		</div>
	);
}
