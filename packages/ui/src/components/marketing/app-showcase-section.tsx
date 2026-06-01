"use client";

import { Button } from "@ui/components/ui/button";
import { Tabs, TabsList, TabsPanel, TabsTab } from "@ui/components/ui/tabs";
import { cn } from "@ui/lib/utils";
import type { ReactNode } from "react";
import { Heading } from "./heading";
import { Text } from "./text";

interface AppFeature {
	id: string;
	icon?: ReactNode;
	tabLabel: string;
	heading: string;
	description: string;
	cta?: { label: string; href: string };
	screenshot?: ReactNode;
	backgroundImage?: string;
}

interface AppShowcaseSectionProps {
	features: AppFeature[];
	className?: string;
}

function AppShowcaseSection({ features, className }: AppShowcaseSectionProps) {
	if (features.length === 0) return null;

	return (
		<section className={cn("py-24 md:py-20", className)}>
			<div className="container">
				<Tabs defaultValue={features[0].id}>
					{/* Tab bar */}
					<div className="border-b border-foreground/15 [&_[data-slot=tabs-list]]:py-0 [&_[data-slot=tabs-tab]]:px-0 [&_[data-slot=tabs-tab]]:py-4 [&_[data-slot=tabs-tab]]:gap-2.5 [&_[data-slot=tabs-tab]]:h-auto [&_[data-slot=tabs-list]]:gap-x-10 [&_[data-slot=tabs-tab]]:opacity-60 [&_[data-slot=tabs-tab][data-active]]:opacity-100 [&_[data-slot=tabs-tab]]:font-normal [&_[data-slot=tabs-tab]]:hover:!bg-transparent [&_[data-slot=tabs-tab]]:hover:opacity-100 [&_[data-slot=tabs-tab]]:hover:text-foreground [&_.ph-icon]:opacity-50 [&_.ph-icon_svg]:!size-5.5 [&_[data-slot=tab-indicator]]:bg-foreground [&_[data-slot=tab-indicator]]:h-0.5">
						<TabsList variant="underline">
							{features.map((feature) => (
								<TabsTab key={feature.id} value={feature.id}>
									{feature.icon && (
										<span className="ph-icon">{feature.icon}</span>
									)}
									{feature.tabLabel}
								</TabsTab>
							))}
						</TabsList>
					</div>

					{/* Feature panels */}
					{features.map((feature) => (
						<TabsPanel key={feature.id} value={feature.id}>
							<div className="flex gap-12 pt-12">
								{/* Left: heading at top, description + CTA at bottom */}
								<div className="flex flex-col justify-between">
									<Heading as="h3" size="lg">
										{feature.heading}
									</Heading>

									<div className="flex flex-col gap-6 max-w-[400px]">
										<Text size="sm">{feature.description}</Text>
										{feature.cta && (
											<div>
												<Button
													colorScheme="secondary"
													render={
														// biome-ignore lint/a11y/useAnchorContent: content provided by Button
														<a href={feature.cta.href} />
													}
													size="lg"
												>
													{feature.cta.label}
												</Button>
											</div>
										)}
									</div>
								</div>

								{/* Right: screenshot area */}
								<div
									className="relative aspect-3/2 w-full max-w-[675px] max-h-[450px] ml-auto overflow-hidden rounded-sm bg-cover bg-center"
									style={
										feature.backgroundImage
											? { backgroundImage: `url(${feature.backgroundImage})` }
											: undefined
									}
								>
									{feature.screenshot && (
										<div className="relative z-10 p-5 pt-8 [&_img]:w-full">
											{feature.screenshot}
										</div>
									)}
								</div>
							</div>
						</TabsPanel>
					))}
				</Tabs>
			</div>
		</section>
	);
}

export { AppShowcaseSection, type AppShowcaseSectionProps, type AppFeature };
