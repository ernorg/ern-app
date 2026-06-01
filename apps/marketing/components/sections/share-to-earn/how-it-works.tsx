"use client";

import { useTranslations } from "next-intl";

const STEPS = [
	{
		id: "share",
		title: "pages_share_to_earn_how_it_works_share_title",
		description: "pages_share_to_earn_how_it_works_share_description",
	},
	{
		id: "earn",
		title: "pages_share_to_earn_how_it_works_earn_title",
		description: "pages_share_to_earn_how_it_works_earn_description",
	},
	{
		id: "collect",
		title: "pages_share_to_earn_how_it_works_collect_title",
		description: "pages_share_to_earn_how_it_works_collect_description",
	},
] as const;

export default function HowItWorks() {
	const t = useTranslations();

	return (
		<section className="container mx-auto mt-16 px-4 sm:px-6 md:mt-32 lg:px-8">
			<div>
				<p className="font-sans text-xs tracking-widest text-black/40 uppercase sm:text-sm">
					{t("pages_share_to_earn_how_it_works_label")}
				</p>
				<h2 className="mt-3 max-w-2xl font-display text-3xl leading-[110%] tracking-[0.02em] text-black sm:text-4xl md:mt-4 md:text-5xl">
					{t("pages_share_to_earn_how_it_works_headline")}
				</h2>

				<div className="mt-8 grid grid-cols-1 gap-4 sm:grid-cols-3 md:mt-12 md:gap-6">
					{STEPS.map((step, index) => (
						<div
							key={step.id}
							className="rounded-xl border border-black/10 p-5 sm:p-6"
						>
							<span className="font-sans text-xs text-black/30 sm:text-sm">
								{String(index + 1).padStart(2, "0")}
							</span>
							<h3 className="mt-2 font-sans font-medium text-base text-black sm:mt-3 sm:text-lg">
								{t(step.title)}
							</h3>
							<p className="mt-2 font-sans text-sm text-black/60 sm:text-base">
								{t(step.description)}
							</p>
						</div>
					))}
				</div>
			</div>
		</section>
	);
}
