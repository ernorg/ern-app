"use client";

import { useTranslations } from "next-intl";

export default function HowItWorks() {
	const t = useTranslations();

	return (
		<section className="container mx-auto mt-16 px-4 sm:px-6 md:mt-32 lg:px-8">
			<div className="max-w-3xl space-y-6 md:space-y-8">
				<div className="space-y-3 md:space-y-4">
					<p className="font-sans text-xs tracking-widest text-black/40 uppercase sm:text-sm">
						{t("pages_about_how_it_works_label")}
					</p>
					<h2 className="font-display text-3xl leading-[110%] tracking-[0.02em] text-black sm:text-4xl md:text-5xl">
						{t("pages_about_how_it_works_headline")}
					</h2>
				</div>

				<div className="space-y-5 font-sans text-base leading-relaxed text-black/70 sm:text-lg md:space-y-6 md:text-xl">
					<p>{t("pages_about_how_it_works_paragraph_1")}</p>
					<p>{t("pages_about_how_it_works_paragraph_2")}</p>
				</div>
			</div>
		</section>
	);
}
