"use client";

import { Button } from "@ui/components/ui/button";
import { cn } from "@ui/lib/utils";
import type { ReactNode } from "react";
import { Eyebrow } from "./eyebrow";
import { Heading } from "./heading";
import { Text } from "./text";

export type Accent =
	| "primary"
	| "emerald"
	| "blue"
	| "graphite"
	| "violet"
	| "amber"
	| "rose";

interface NewsPost {
	title: string;
	excerpt?: string;
	href: string;
	category?: string;
	categoryTone?: Accent;
	ctaLabel?: string;
	date?: string;
	/** Image element rendered inside the featured variant's image panel */
	image?: ReactNode;
}

interface NewsCardProps {
	post: NewsPost;
	/** @default "default" */
	variant?: "default" | "featured";
	className?: string;
}

/** Whole-card hover background. */
const accentBg: Record<Accent, string> = {
	primary: "hover:bg-primary",
	emerald: "hover:bg-accent-emerald",
	blue: "hover:bg-accent-blue",
	graphite: "hover:bg-accent-graphite",
	violet: "hover:bg-accent-violet",
	amber: "hover:bg-accent-amber",
	rose: "hover:bg-accent-rose",
};

/** CSS utility class for scoping accent colours. */
const accentScope: Record<Accent, string> = {
	primary: "accent-scope-primary",
	emerald: "accent-scope-emerald",
	blue: "accent-scope-blue",
	graphite: "accent-scope-graphite",
	violet: "accent-scope-violet",
	amber: "accent-scope-amber",
	rose: "accent-scope-rose",
};

/** Accent overlay that glazes over the featured image on hover. */
const accentOverlay: Record<Accent, string> = {
	primary: "group-hover:bg-primary/80",
	emerald: "group-hover:bg-accent-emerald/80",
	blue: "group-hover:bg-accent-blue/80",
	graphite: "group-hover:bg-accent-graphite/80",
	violet: "group-hover:bg-accent-violet/80",
	amber: "group-hover:bg-accent-amber/80",
	rose: "group-hover:bg-accent-rose/80",
};

/**
 * Unified news card — two visual variants backed by the same accent system.
 *
 * **default** — vertical card for grids and carousels. The entire card floods
 * with the category accent colour on hover.
 *
 * **featured** — image on top, content below. On hover, the accent colour floods
 * the whole card and the image fades to reveal it.
 */
function NewsCard({ post, variant = "default", className }: NewsCardProps) {
	const accent = post.categoryTone ?? "primary";

	if (variant === "featured") {
		return (
			<a
				href={post.href}
				className={cn(
					"group flex h-full overflow-hidden rounded-xl bg-card transition-colors duration-200",
					/* Stack vertically on mobile, horizontal on sm+ */
					"flex-col sm:flex-row",
					accentBg[accent],
					className,
				)}
			>
				{/* Image panel — left side on desktop, top on mobile */}
				{post.image && (
					<div className="relative min-h-[180px] max-h-[240px] sm:max-h-none shrink-0 overflow-hidden bg-muted sm:w-1/3">
						<div className="absolute inset-0 transition-[filter] duration-500 ease-[cubic-bezier(0.16,1,0.3,1)] group-hover:grayscale">
							{post.image}
						</div>
						<div
							className={cn(
								"absolute inset-0 bg-transparent transition-colors duration-500 ease-[cubic-bezier(0.16,1,0.3,1)]",
								accentOverlay[accent],
							)}
						/>
					</div>
				)}

				{/* Content panel — right side */}
				<div className="flex flex-1 flex-col p-6 sm:p-8 lg:p-10">
					<div className={cn(accentScope[accent], "flex flex-col gap-5")}>
						{(post.category || post.date) && (
							<div className="flex items-center gap-3">
								{post.category && (
									<Eyebrow as="p" tone={accent}>
										{post.category}
									</Eyebrow>
								)}
								{post.date && <Text size="sm">{post.date}</Text>}
							</div>
						)}

						<Heading as="h2" size="xl" className="line-clamp-3">
							{post.title}
						</Heading>

						{post.excerpt && (
							<Text size="lg" className="line-clamp-3">
								{post.excerpt}
							</Text>
						)}
					</div>

					<div className="mt-auto pt-2">
						<Button
							colorScheme="secondary"
							size="lg"
							variant="soft"
							render={<span aria-hidden="true" />}
							groupHoverInvert
						>
							{post.ctaLabel ?? "Read article"}
						</Button>
					</div>
				</div>
			</a>
		);
	}

	/* Default — vertical card */
	return (
		<a
			href={post.href}
			className={cn(
				"group flex min-h-[260px] flex-col rounded-xl bg-card p-6 transition-colors duration-200 sm:min-h-[475px] sm:p-8",
				accentBg[accent],
				className,
			)}
		>
			<div className={cn(accentScope[accent], "flex flex-col gap-5")}>
				{post.category && (
					<Eyebrow as="p" tone={accent}>
						{post.category}
					</Eyebrow>
				)}
				<div className="flex flex-col gap-2">
					<Heading as="h3" size="lg" className="line-clamp-3">
						{post.title}
					</Heading>
					{post.excerpt && (
						<Text size="base" className="line-clamp-4">
							{post.excerpt}
						</Text>
					)}
				</div>
			</div>
			<div className="mt-auto pt-6">
				<Button
					colorScheme="secondary"
					size="lg"
					variant="soft"
					render={<span aria-hidden="true" />}
					groupHoverInvert
				>
					{post.ctaLabel ?? "Read more"}
				</Button>
			</div>
		</a>
	);
}

export { NewsCard, type NewsCardProps, type NewsPost };
