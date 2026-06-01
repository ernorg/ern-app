"use client";

import { mergeProps } from "@base-ui/react/merge-props";
import { useRender } from "@base-ui/react/use-render";
import { cn } from "@ui/lib/utils";
import { cva, type VariantProps } from "class-variance-authority";
import type * as React from "react";

const buttonVariants = cva(
	"relative inline-flex shrink-0 cursor-pointer items-center justify-center gap-2 whitespace-nowrap rounded-full border font-normal outline-none transition-shadow pointer-coarse:after:absolute pointer-coarse:after:size-full pointer-coarse:after:min-h-11 pointer-coarse:after:min-w-11 focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-offset-1 focus-visible:ring-offset-background disabled:pointer-events-none disabled:cursor-not-allowed disabled:opacity-50 [&_svg:not([class*='opacity-'])]:opacity-80 [&_svg]:pointer-events-none [&_svg]:-mx-0.5 [&_svg]:shrink-0",
	{
		defaultVariants: {
			size: "default",
			variant: "solid",
			colorScheme: "secondary",
		},
		variants: {
			size: {
				sm: "h-9 gap-1.5 px-3 text-xs sm:h-8 sm:px-3 [&_svg:not([class*='size-'])]:size-3.5",
				default:
					"h-11 px-5 text-sm sm:h-10 sm:px-4.5 [&_svg:not([class*='size-'])]:size-4",
				lg: "h-12 px-7 text-[15px] sm:h-11 sm:px-6 [&_svg:not([class*='size-'])]:size-[18px]",
				xl: "h-16 px-10 text-base sm:h-14 sm:px-9 [&_svg:not([class*='size-'])]:size-5",
				"icon-sm":
					"size-8 rounded-full sm:size-7 [&_svg:not([class*='size-'])]:size-3.5",
				icon: "size-10 rounded-full sm:size-9 [&_svg:not([class*='size-'])]:size-4",
				"icon-lg":
					"size-12 rounded-full sm:size-11 [&_svg:not([class*='size-'])]:size-[18px]",
				"icon-xl":
					"size-16 rounded-full sm:size-14 [&_svg:not([class*='size-'])]:size-6",
			},
			variant: {
				solid: "",
				soft: "border-transparent",
				ghost: "border-transparent",
				link: "h-auto rounded-none border-transparent p-0 shadow-none",
				// Backward-compatible aliases for tools-web
				outline: "border-transparent",
				brand: "",
			},
			colorScheme: {
				primary: "",
				secondary: "",
				destructive: "",
			},
		},
		compoundVariants: [
			// Primary (orange) — brand moments, main CTAs
			{
				variant: "solid",
				colorScheme: "primary",
				class:
					"border-primary bg-primary text-primary-foreground [:hover,[data-pressed]]:bg-primary/90",
			},
			{
				variant: "soft",
				colorScheme: "primary",
				class:
					"bg-foreground/10 text-primary [:hover,[data-pressed]]:bg-foreground/15",
			},
			{
				variant: "ghost",
				colorScheme: "primary",
				class: "text-primary [:hover,[data-pressed]]:bg-primary/10",
			},
			{
				variant: "link",
				colorScheme: "primary",
				class: "text-primary [:hover,[data-pressed]]:text-primary/80",
			},

			// Secondary (neutral) — default, most actions
			{
				variant: "solid",
				colorScheme: "secondary",
				class:
					"border-foreground/10 bg-foreground text-background [:hover,[data-pressed]]:bg-foreground/90",
			},
			{
				variant: "soft",
				colorScheme: "secondary",
				class:
					"bg-foreground/10 text-foreground [:hover,[data-pressed]]:bg-foreground/15",
			},
			{
				variant: "ghost",
				colorScheme: "secondary",
				class: "text-foreground [:hover,[data-pressed]]:bg-accent",
			},
			{
				variant: "link",
				colorScheme: "secondary",
				class: "text-foreground [:hover,[data-pressed]]:text-foreground/70",
			},

			// Destructive (red) — dangerous actions
			{
				variant: "solid",
				colorScheme: "destructive",
				class:
					"border-destructive bg-destructive text-white [:hover,[data-pressed]]:bg-destructive/90",
			},
			{
				variant: "soft",
				colorScheme: "destructive",
				class:
					"bg-foreground/10 text-destructive-foreground [:hover,[data-pressed]]:bg-foreground/15",
			},
			{
				variant: "ghost",
				colorScheme: "destructive",
				class:
					"text-destructive-foreground [:hover,[data-pressed]]:bg-destructive/10",
			},
			{
				variant: "link",
				colorScheme: "destructive",
				class:
					"text-destructive-foreground [:hover,[data-pressed]]:text-destructive-foreground/80",
			},

			// Backward-compatible alias: outline → soft
			{
				variant: "outline",
				colorScheme: "primary",
				class:
					"bg-foreground/10 text-primary [:hover,[data-pressed]]:bg-foreground/15",
			},
			{
				variant: "outline",
				colorScheme: "secondary",
				class:
					"bg-foreground/10 text-foreground [:hover,[data-pressed]]:bg-foreground/15",
			},
			{
				variant: "outline",
				colorScheme: "destructive",
				class:
					"bg-foreground/10 text-destructive-foreground [:hover,[data-pressed]]:bg-foreground/15",
			},

			// Backward-compatible alias: brand → solid primary
			{
				variant: "brand",
				colorScheme: "primary",
				class:
					"border-primary bg-primary text-primary-foreground [:hover,[data-pressed]]:bg-primary/90",
			},
			{
				variant: "brand",
				colorScheme: "secondary",
				class:
					"border-primary bg-primary text-primary-foreground [:hover,[data-pressed]]:bg-primary/90",
			},
			{
				variant: "brand",
				colorScheme: "destructive",
				class:
					"border-primary bg-primary text-primary-foreground [:hover,[data-pressed]]:bg-primary/90",
			},
		],
	},
);

interface ButtonProps extends useRender.ComponentProps<"button"> {
	variant?: VariantProps<typeof buttonVariants>["variant"];
	colorScheme?: VariantProps<typeof buttonVariants>["colorScheme"];
	size?: VariantProps<typeof buttonVariants>["size"];
	/** Inverts to solid foreground/background on parent group hover. For decorative CTAs inside linked cards. */
	groupHoverInvert?: boolean;
}

function Button({
	className,
	variant,
	colorScheme,
	size,
	groupHoverInvert,
	render,
	...props
}: ButtonProps) {
	const typeValue: React.ButtonHTMLAttributes<HTMLButtonElement>["type"] =
		render ? undefined : "button";

	const defaultProps = {
		className: cn(
			buttonVariants({ className, colorScheme, size, variant }),
			groupHoverInvert &&
				"pointer-events-none group-hover:bg-foreground group-hover:text-background",
		),
		"data-slot": "button",
		type: typeValue,
	};

	return useRender({
		defaultTagName: "button",
		props: mergeProps<"button">(defaultProps, props),
		render,
	});
}

export { Button, buttonVariants };
