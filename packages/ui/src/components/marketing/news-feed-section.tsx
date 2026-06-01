"use client";

import { CaretLeft, CaretRight } from "@phosphor-icons/react";
import { Button } from "@ui/components/ui/button";
import { cn } from "@ui/lib/utils";
import useEmblaCarousel from "embla-carousel-react";
import { useCallback, useEffect, useState } from "react";
import { NewsCard, type NewsPost } from "./news-card";
import { SectionIntro, type SectionIntroCta } from "./section-intro";

interface NewsFeedSectionProps {
	eyebrow?: string;
	heading: string;
	headingSize?: "lg" | "2xl";
	description?: string;
	cta?: SectionIntroCta;
	posts: NewsPost[];
	prevLabel?: string;
	nextLabel?: string;
	className?: string;
}

const SLIDE_GAP = "1.25rem";

function NewsFeedSection({
	eyebrow,
	heading,
	headingSize,
	description,
	cta,
	posts,
	prevLabel = "Previous",
	nextLabel = "Next",
	className,
}: NewsFeedSectionProps) {
	const [emblaRef, emblaApi] = useEmblaCarousel({
		align: "start",
		slidesToScroll: 1,
		containScroll: "trimSnaps",
	});

	const [canScrollPrev, setCanScrollPrev] = useState(false);
	const [canScrollNext, setCanScrollNext] = useState(true);

	const onSelect = useCallback(() => {
		if (!emblaApi) return;
		setCanScrollPrev(emblaApi.canScrollPrev());
		setCanScrollNext(emblaApi.canScrollNext());
	}, [emblaApi]);

	useEffect(() => {
		if (!emblaApi) return;
		onSelect();
		emblaApi.on("select", onSelect);
		emblaApi.on("reInit", onSelect);
		return () => {
			emblaApi.off("select", onSelect);
			emblaApi.off("reInit", onSelect);
		};
	}, [emblaApi, onSelect]);

	return (
		<section className={cn("py-14 md:py-32", className)}>
			<div className="container">
				{/* Header with intro + nav buttons */}
				<div className="flex flex-col gap-6 sm:flex-row sm:items-end sm:justify-between sm:gap-8">
					<SectionIntro
						description={description}
						eyebrow={eyebrow}
						heading={heading}
						headingSize={headingSize}
					/>
					<div className="hidden shrink-0 items-center gap-3 sm:flex">
						<Button
							aria-label={prevLabel}
							colorScheme="secondary"
							disabled={!canScrollPrev}
							onClick={() => emblaApi?.scrollPrev()}
							size="icon-xl"
							variant={canScrollPrev ? "solid" : "soft"}
						>
							<CaretLeft weight="bold" />
						</Button>
						<Button
							aria-label={nextLabel}
							colorScheme="secondary"
							disabled={!canScrollNext}
							onClick={() => emblaApi?.scrollNext()}
							size="icon-xl"
							variant={canScrollNext ? "solid" : "soft"}
						>
							<CaretRight weight="bold" />
						</Button>
					</div>
				</div>
			</div>

			{/*
			  Carousel inside the container for automatic left-alignment.
			  The viewport extends full-width via negative margins, with
			  matching padding to push content back to the container edge.
			  Cards clip at the screen edge (not the container edge).
			*/}
			<div className="container mt-12 lg:mt-16" style={{ overflow: "visible" }}>
				<div
					ref={emblaRef}
					style={{
						overflow: "hidden",
						marginLeft: "calc(-50vw + 50%)",
						marginRight: "calc(-50vw + 50%)",
						paddingLeft: "calc(50vw - 50%)",
						paddingRight: "calc(50vw - 50%)",
					}}
				>
					<div
						style={{
							display: "flex",
							touchAction: "pan-y pinch-zoom",
							marginLeft: `calc(${SLIDE_GAP} * -1)`,
						}}
					>
						{posts.map((post) => (
							<div
								key={post.href}
								className="flex"
								style={{
									flex: "0 0 auto",
									minWidth: 0,
									paddingLeft: SLIDE_GAP,
								}}
							>
								{/* Fixed carousel width on the wrapper; NewsCard itself is unconstrained */}
								<div className="flex h-full w-[85vw] sm:w-[350px] lg:w-[400px]">
									<NewsCard post={post} />
								</div>
							</div>
						))}
					</div>
				</div>
			</div>

			{cta && (
				<div className="container mt-12 flex justify-center">
					<Button
						colorScheme="secondary"
						render={
							// biome-ignore lint/a11y/useAnchorContent: content provided by Button
							<a href={cta.href} />
						}
						size="lg"
						variant="solid"
					>
						{cta.label}
					</Button>
				</div>
			)}
		</section>
	);
}

export { NewsFeedSection, type NewsFeedSectionProps };
