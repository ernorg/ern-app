"use client";

import { useTranslations } from "next-intl";

const PARTNERS = [{ name: "Aave" }, { name: "Ethereum" }, { name: "Uniswap" }];

interface InfrastructureLogosProps {
	showLabel?: boolean;
	showHeadline?: boolean;
}

export default function InfrastructureLogos({
	showLabel = true,
	showHeadline = true,
}: InfrastructureLogosProps) {
	const t = useTranslations();

	return (
		<div>
			{showLabel && (
				<p className="font-sans text-xs tracking-widest text-black/40 uppercase sm:text-sm">
					{t("components_shared_infrastructure_label")}
				</p>
			)}
			{showHeadline && (
				<h2 className="mt-4 font-display text-4xl leading-[110%] tracking-[0.02em] text-black md:text-5xl">
					{t("components_shared_infrastructure_headline")}
				</h2>
			)}

			<div className="mt-12 grid grid-cols-1 gap-4 sm:grid-cols-3">
				{PARTNERS.map((partner) => (
					<div
						key={partner.name}
						className="flex h-24 items-center justify-center rounded-xl bg-black/5 md:h-32"
					>
						<span className="font-sans text-lg text-black/30">
							{partner.name}
						</span>
					</div>
				))}
			</div>
		</div>
	);
}
