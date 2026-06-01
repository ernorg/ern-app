"use client";

import Image from "next/image";
import { useTranslations } from "next-intl";

export default function AboutHero() {
	const t = useTranslations();

	return (
		<section className="container mx-auto mt-[100px] px-4 sm:px-6 md:mt-[140px] lg:px-8">
			<div className="max-w-4xl space-y-4 md:space-y-6">
				<div className="h-1 w-8 rounded-full bg-primary md:w-12" />
				<h1 className="font-display text-4xl leading-[110%] tracking-[0.02em] text-black sm:text-5xl md:text-7xl">
					{t("pages_about_hero_headline")}
				</h1>
				<p className="font-sans text-base leading-relaxed text-black/70 sm:text-lg md:text-xl">
					{t("pages_about_hero_subtext")}
				</p>
			</div>

			<div className="relative mt-8 overflow-hidden rounded-3xl md:mt-12">
				<Image
					src="/images/forest.jpg"
					alt={t("pages_about_title")}
					width={1450}
					height={600}
					className="h-[280px] w-full object-cover object-center sm:h-[340px] md:h-[480px]"
					priority
				/>
				<div className="absolute inset-0 bg-gradient-to-t from-black/20 via-transparent to-transparent" />
				<div className="absolute inset-0 bg-gradient-to-r from-primary/15 via-transparent to-transparent" />
			</div>
		</section>
	);
}
