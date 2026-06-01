"use client";

import { useTranslations } from "next-intl";

const FEATURES = [
	{
		id: "bug_bounty",
		title: "components_shared_trust_features_bug_bounty_title",
		description: "components_shared_trust_features_bug_bounty_description",
	},
	{
		id: "aave_custody",
		title: "components_shared_trust_features_aave_custody_title",
		description: "components_shared_trust_features_aave_custody_description",
	},
	{
		id: "no_admin_keys",
		title: "components_shared_trust_features_no_admin_keys_title",
		description: "components_shared_trust_features_no_admin_keys_description",
	},
	{
		id: "withdraw_anytime",
		title: "components_shared_trust_features_withdraw_anytime_title",
		description:
			"components_shared_trust_features_withdraw_anytime_description",
	},
] as const;

interface TrustFeaturesProps {
	showLabel?: boolean;
	showHeadline?: boolean;
	columns?: 2 | 4;
}

export default function TrustFeatures({
	showLabel = true,
	showHeadline = true,
	columns = 2,
}: TrustFeaturesProps) {
	const t = useTranslations();

	return (
		<div>
			{showLabel && (
				<p className="font-sans text-xs tracking-widest text-primary/70 uppercase sm:text-sm">
					{t("components_shared_trust_features_label")}
				</p>
			)}
			{showHeadline && (
				<h2 className="mt-3 max-w-2xl font-display text-3xl leading-[110%] tracking-[0.02em] text-foreground sm:text-4xl md:mt-4 md:text-5xl">
					{t("components_shared_trust_features_headline")}
				</h2>
			)}

			<div
				className={`mt-8 grid grid-cols-1 gap-4 md:mt-12 md:gap-6 ${columns === 4 ? "sm:grid-cols-2 lg:grid-cols-4" : "sm:grid-cols-2"}`}
			>
				{FEATURES.map((feature) => (
					<div
						key={feature.id}
						className="rounded-xl bg-foreground/5 p-5 transition-colors duration-200 hover:bg-card-hover hover:shadow-card-hover sm:p-6"
					>
						<h3 className="font-sans font-medium text-base text-foreground sm:text-lg">
							{t(feature.title)}
						</h3>
						<p className="mt-2 font-sans text-sm text-muted-foreground sm:text-base">
							{t(feature.description)}
						</p>
					</div>
				))}
			</div>
		</div>
	);
}
