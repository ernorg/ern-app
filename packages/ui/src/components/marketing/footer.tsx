"use client";

import { DefaultLink } from "@ui/components/marketing/default-link";
import { Eyebrow } from "@ui/components/marketing/eyebrow";
import { Text } from "@ui/components/marketing/text";
import { Button } from "@ui/components/ui/button";
import { cn } from "@ui/lib/utils";
import type { MouseEventHandler, ReactNode } from "react";

interface FooterLink {
	label: string;
	href: string;
	isExternal?: boolean;
}

interface FooterColumn {
	title: string;
	links: FooterLink[];
}

interface SocialLink {
	icon: ReactNode;
	href: string;
	label: string;
}

interface LegalLink {
	label: string;
	href?: string;
	onClick?: MouseEventHandler<HTMLElement>;
}

interface FooterProps {
	/** Logo element — typically the full brand logo */
	logo: ReactNode;
	/** Short brand description below the logo */
	description?: string;
	/** Link columns with grouped navigation */
	columns?: FooterColumn[];
	/** Social media icon links */
	socialLinks?: SocialLink[];
	/** Legal links shown in the bottom bar (Terms, Privacy, etc.) */
	legalLinks?: LegalLink[];
	/** Accessible label for the legal links navigation */
	legalLinksLabel?: string;
	/** Copyright text — use {year} for current year */
	copyrightText?: string;
	/** Link component wrapper for framework-specific routing */
	linkComponent?: React.ComponentType<{
		href: string;
		children: ReactNode;
		className?: string;
		target?: string;
		rel?: string;
		onClick?: MouseEventHandler<HTMLElement>;
	}>;
	/** Additional className */
	className?: string;
}

function Footer({
	logo,
	description,
	columns = [],
	socialLinks = [],
	legalLinks = [],
	legalLinksLabel,
	copyrightText = "\u00a9 Ern {year}. All rights reserved.",
	linkComponent: Link = DefaultLink,
	className,
}: FooterProps) {
	const formattedCopyright = copyrightText.replace(
		"{year}",
		new Date().getFullYear().toString(),
	);

	return (
		<footer className={cn("w-full", className)}>
			<div className="container">
				{/* Main content */}
				<div className="grid grid-cols-1 gap-y-12 py-16 md:grid-cols-[1fr_auto] md:gap-x-16 lg:gap-x-24">
					{/* Brand column */}
					<div className="max-w-sm space-y-5">
						<div>{logo}</div>
						{description && <Text size="sm">{description}</Text>}
						{socialLinks.length > 0 && (
							<div className="flex items-center gap-1">
								{socialLinks.map((social) => (
									<Button
										key={social.label}
										render={
											// biome-ignore lint/a11y/useAnchorContent: content provided by Button children
											<a
												href={social.href}
												rel="noopener noreferrer"
												target="_blank"
											/>
										}
										className="text-muted-foreground"
										colorScheme="secondary"
										size="icon-sm"
										variant="ghost"
									>
										<span className="sr-only">{social.label}</span>
										{social.icon}
									</Button>
								))}
							</div>
						)}
					</div>

					{/* Navigation columns */}
					{columns.length > 0 && (
						<div className="flex flex-wrap gap-x-12 gap-y-8 lg:gap-x-20">
							{columns.map((column) => (
								<div className="flex flex-col gap-4" key={column.title}>
									<Eyebrow as="p">{column.title}</Eyebrow>
									<nav
										aria-label={column.title}
										className="flex flex-col gap-3"
									>
										{column.links.map((link) => (
											<Link
												className="text-foreground text-sm transition-colors hover:text-foreground/70"
												href={link.href}
												key={link.href}
												rel={
													link.isExternal ? "noopener noreferrer" : undefined
												}
												target={link.isExternal ? "_blank" : undefined}
											>
												{link.label}
											</Link>
										))}
									</nav>
								</div>
							))}
						</div>
					)}
				</div>

				{/* Divider */}
				<div className="h-px bg-foreground/10" />

				{/* Bottom bar */}
				<div className="flex flex-col gap-4 py-6 sm:flex-row sm:items-center sm:justify-between">
					<Eyebrow as="p" size="sm">
						{formattedCopyright}
					</Eyebrow>

					{legalLinks.length > 0 && (
						<nav
							aria-label={legalLinksLabel ?? "Legal"}
							className="flex items-center gap-x-6"
						>
							{legalLinks.map((link) => (
								<Link
									className="group"
									href={link.href ?? "#"}
									key={link.label}
									onClick={link.onClick}
								>
									<Eyebrow
										as="span"
										className="transition-colors group-hover:text-foreground group-focus-visible:text-foreground"
										size="sm"
									>
										{link.label}
									</Eyebrow>
								</Link>
							))}
						</nav>
					)}
				</div>
			</div>
		</footer>
	);
}

export {
	Footer,
	type FooterProps,
	type FooterLink,
	type FooterColumn,
	type SocialLink,
	type LegalLink,
};
