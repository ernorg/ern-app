import type { ReactNode } from "react";

/**
 * Shared layout for legal pages (Terms, Privacy Policy).
 * Renders a consistent hero section with an accent bar, title, subtitle,
 * "last updated" date, and a prose article container.
 */
export function LegalPageLayout({
	title,
	subtitle,
	lastUpdated,
	children,
}: {
	title: string;
	subtitle: string;
	lastUpdated: string;
	children: ReactNode;
}) {
	return (
		<main className="container mx-auto mb-16 pt-12 px-4 sm:px-6 md:mb-32 md:pt-16 lg:px-8">
			{/* Hero */}
			<div className="max-w-4xl space-y-4 md:space-y-6">
				<div className="h-1 w-8 rounded-full bg-primary md:w-12" />
				<h1 className="font-display text-4xl leading-[110%] tracking-[0.02em] text-black sm:text-5xl md:text-7xl">
					{title}
				</h1>
				<p className="font-sans text-base leading-relaxed text-black/70 sm:text-lg md:text-xl">
					{subtitle}
				</p>
				<p className="font-sans text-sm text-black/40">{lastUpdated}</p>
			</div>

			{/* Content */}
			<article className="mt-12 max-w-4xl md:mt-16">{children}</article>
		</main>
	);
}

/**
 * Highlighted callout box used for important notices at the top of legal pages.
 */
export function LegalCallout({ children }: { children: ReactNode }) {
	return (
		<div className="rounded-xl border border-black/10 bg-black/[0.02] p-5 md:p-6">
			<p className="font-sans font-medium text-sm leading-relaxed text-black/90 md:text-base">
				{children}
			</p>
		</div>
	);
}

/**
 * Top-level section inside a legal page article.
 */
export function Section({
	title,
	children,
}: {
	title: string;
	children: ReactNode;
}) {
	return (
		<section className="mt-10 border-black/5 border-t pt-10 first:mt-8 first:border-t-0 first:pt-0 md:mt-12 md:pt-12">
			<h2 className="font-display text-2xl leading-tight tracking-[0.01em] text-black md:text-3xl">
				{title}
			</h2>
			<div className="mt-4 space-y-4 font-sans text-base leading-relaxed text-black/70 [&>p>a]:font-medium [&>p>a]:text-[var(--color-primary)] [&>p>a]:hover:underline [&>p>strong]:font-semibold [&>p>strong]:text-black/90 [&>ul>li>strong]:font-semibold [&>ul>li>strong]:text-black/90 [&>ul]:list-disc [&>ul]:space-y-2 [&>ul]:pl-5">
				{children}
			</div>
		</section>
	);
}

/**
 * Nested subsection inside a Section.
 */
export function Subsection({
	title,
	children,
}: {
	title: string;
	children: ReactNode;
}) {
	return (
		<div className="mt-6">
			<h3 className="font-display text-lg tracking-[0.01em] text-black md:text-xl">
				{title}
			</h3>
			<div className="mt-3 space-y-3 font-sans text-base leading-relaxed text-black/70 [&>p>a]:font-medium [&>p>a]:text-[var(--color-primary)] [&>p>a]:hover:underline [&>p>strong]:font-semibold [&>p>strong]:text-black/90 [&>ul>li>strong]:font-semibold [&>ul>li>strong]:text-black/90 [&>ul]:list-disc [&>ul]:space-y-2 [&>ul]:pl-5">
				{children}
			</div>
		</div>
	);
}
