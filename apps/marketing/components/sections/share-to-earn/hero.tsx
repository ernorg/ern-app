"use client";

import { useTranslations } from "next-intl";

export default function ShareHero() {
	const t = useTranslations();

	return (
		<section className="container mx-auto mt-[100px] px-4 sm:px-6 md:mt-[140px] lg:px-8">
			<div className="max-w-3xl space-y-4 md:space-y-6">
				<div className="h-1 w-8 rounded-full bg-primary md:w-12" />
				<h1 className="font-display text-4xl leading-[110%] tracking-[0.02em] text-black sm:text-5xl md:text-7xl">
					{t("pages_share_to_earn_hero_headline")}
				</h1>
				<p className="font-sans text-base leading-relaxed text-black/70 sm:text-lg md:text-xl">
					{t("pages_share_to_earn_hero_subtext")}
				</p>
				<p className="font-sans text-sm text-black/60 sm:text-base">
					{t("pages_share_to_earn_hero_instructions")}
				</p>
			</div>
		</section>
	);
}
